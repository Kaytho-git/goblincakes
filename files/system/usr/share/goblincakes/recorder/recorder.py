"""recorder – shared core of GoblinRecorder (the window /usr/bin/goblin-recorder and the
user service /usr/libexec/goblincakes-recorder).

Automatic WoW recordings on Linux: the service follows WoW's combat log and steers OBS
(Flatpak com.obsproject.Studio) through its built-in obs-websocket 5 – recording starts
when a Mythic+ key starts or a raid boss is pulled, and stops just after the end.

Settings: ~/.config/goblincakes/recorder.json. Status for the window:
~/.cache/goblincakes/recorder-status.json. Each video gets a .json beside it with what it
shows (boss, difficulty, kill/wipe, deaths as marks) and a .jpg thumbnail.
"""
import base64
import bisect
import glob
import hashlib
import json
import math
import os
import re
import secrets
import shutil
import socket
import statistics
import struct
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

HOME = Path.home()
CONFIG_DIR = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config")) / "goblincakes"
CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache")) / "goblincakes"
CONFIG_FILE = CONFIG_DIR / "recorder.json"
STATUS_FILE = CACHE_DIR / "recorder-status.json"
# "Testa inspelningen" in the window (15 Oct, the user's wish): the window writes this file, the
# service records TEST_SECONDS of the screen with the current settings
TEST_REQUEST = CACHE_DIR / "recorder-test"
TEST_SECONDS = 30
QUALITY_NAMES = {"best": "Bäst", "high": "Hög", "normal": "Normal", "small": "Liten"}
OVERLAY_DIR = CONFIG_DIR / "recorder-overlays"  # copies of the images you cover parts of the video with

OBS_APP = "com.obsproject.Studio"
OBS_AUDIO_PLUGIN = "com.obsproject.Studio.Plugin.PipeWireAudioCapture"
OBS_CONFIG = HOME / ".var/app" / OBS_APP / "config/obs-studio"
WS_CONFIG = OBS_CONFIG / "plugin_config/obs-websocket/config.json"
OBS_NAME = "GOBLINCAKES"  # profile, scene collection and scene
WOW_LOGS = Path(os.environ.get("GOBLINCAKES_RECORDER_LOGS", HOME / "Games/WoW"))  # <Version>/Logs (goblincakes-wow-links)

DEFAULTS = {
    "folder": str(HOME / "Videos/WoW"),
    "fps": 60,
    "cs2Fps": 30,
    "cs2Quality": "high",  # CS2's own quality (24 Oct, the user's wish)  # CS2's own (24 Oct, the user: 30 is enough for quick clips – and costs the game less)
    "codec": "h264",  # h264 | hevc | av1 (NVENC on the graphics card) | x264 (processor)
    "raid": True,
    "mplus": True,
    "arena": True,  # 2v2, 3v3, Solo Shuffle, Skirmish – the whole match
    "raidLevels": ["lfr", "normal", "heroic", "mythic"],  # which raid difficulties to record
    "mplusMin": 2,  # keys from this level up
    "autoStartObs": True,
    "mic": True,  # your microphone on tracks 1 and 3 (with noise suppression)
    "capture": "all",  # all = WoW, Discord and your microphone on three tracks | wow = only the game, one track
    "cs2Capture": "all",  # the same for CS2: all | game
    "gameBoost": 12,
    "micGate": "normal",  # off | normal | strong | keys – after the noise suppression, see MIC_GATES
    "quality": "normal",  # best | high | normal | small – see QUALITY_MBIT/encoder_settings  # dB louder game sound – WoW plays quietly next to Discord
    "overlays": [],  # boxes over the video: {"file": image or "" = black, "text", "x", "y", "w", "h" as 0–1 of the picture}
    "postRoll": 5,  # seconds after the end
    "maxGB": 100,  # oldest videos are removed above this
    "closeAction": "ask",  # the window's ✕: ask | tray = hide in the system tray | quit
    "keepWipes": False,  # False: only kills stay when WoW closes (and 2 wipes per raid boss meanwhile)
    "cs2": True,  # Counter-Strike 2 matches, from the end of the warm-up to the end (needs the GSI file)
    "cs2Modes": ["competitive", "scrimcomp2v2"],  # see CS2_MODES; "other" = every mode not in it (rush, Arms Race …)
    "cs2KeepMatch": False,  # False: the whole match goes when its clips (2K–ACE, all kills) are made
}

CODECS = {"h264": "NVENC H.264", "hevc": "NVENC HEVC", "av1": "NVENC AV1", "x264": "x264"}
RAID_DIFFICULTIES = {14: "Normal", 15: "Heroic", 16: "Mythic", 17: "LFR"}  # WoW's difficultyID → name
if os.environ.get("GOBLINCAKES_RECORDER_DUNGEON_BOSSES"):  # tests: dungeon bosses count as raid bosses
    RAID_DIFFICULTIES.update({1: "Normal", 2: "Heroic", 23: "Mythic"})


def raid_level_wanted(cfg, difficulty_id):
    """Is this raid difficulty ticked in GoblinRecorder (LFR/Normal/Heroic/Mythic)?"""
    name = RAID_DIFFICULTIES.get(difficulty_id, "").lower()
    return bool(cfg.get("raid")) and name in (cfg.get("raidLevels") or [])
DUNGEON_DIFFICULTIES = {1: "Normal", 2: "Heroic", 8: "Mythic+", 23: "Mythic"}

# Tracks in the video: 1 = everything, 2 = the game, 3 = Discord + your microphone
TRACK_NAMES = ["Allt", "WoW", "Discord"]


def only_game(cfg, game="wow"):
    """Only the game's sound in the videos (Inställningar → Ljud → Filmen fångar, one choice per game)."""
    return cfg.get("cs2Capture") == "game" if game == "cs2" else cfg.get("capture") == "wow"


def track_names(cfg, game="WoW"):
    names = [game if n == "WoW" else n for n in TRACK_NAMES]
    return [game] if only_game(cfg, game.lower()) else names
AUDIO_INPUTS = [
    {"name": "WoW-ljud", "target": "World of Warcraft", "tracks": [1, 2]},
    {"name": "CS2-ljud", "target": "cs2", "tracks": [1, 2]},  # the program's name in PipeWire (heard in a real match 22 Oct)
    {"name": "Discord-ljud", "target": "Discord", "tracks": [1, 3]},
]


# ---------------------------------------------------------------- settings

def load_config():
    cfg = dict(DEFAULTS)
    try:
        cfg.update(json.loads(CONFIG_FILE.read_text()))
    except (OSError, ValueError):
        pass
    return cfg


def save_config(cfg):
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    tmp = CONFIG_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(cfg, indent=2, ensure_ascii=False) + "\n")
    tmp.replace(CONFIG_FILE)


def write_status(status):
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = STATUS_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(status, ensure_ascii=False))
    tmp.replace(STATUS_FILE)


def read_status():
    try:
        return json.loads(STATUS_FILE.read_text())
    except (OSError, ValueError):
        return {}


# ---------------------------------------------------------------- OBS

def obs_installed():
    return subprocess.run(["flatpak", "info", OBS_APP], capture_output=True).returncode == 0


def audio_plugin_installed():
    return subprocess.run(["flatpak", "info", OBS_AUDIO_PLUGIN], capture_output=True).returncode == 0


# Optimization P2 (11 Nov): one look through /proc answers "WoW? CS2? OBS?" – three pgrep (25 ms each, the
# service asked ~once a second) became one read of ~5 ms; the service reuses it for a few seconds (max_age).
# Same matches as the pgreps before: comm "obs"/"cs2" (pgrep -x), the WoW pattern on the whole command line
# (pgrep -if), all users' processes.
WOW_EXE = re.compile(r"[/\\]_[a-z_]+_[/\\]wow[a-z]*\.exe", re.IGNORECASE)
_processes = (0.0, frozenset())


def processes(max_age=0.0):
    """{"obs", "cs2", "wow"} – the ones that run (read at most max_age seconds ago)."""
    global _processes
    now = time.monotonic()
    if max_age and now - _processes[0] <= max_age:
        return _processes[1]
    found = set()
    me = os.getpid()
    for name in os.listdir("/proc"):
        if not name.isdigit() or int(name) == me:
            continue
        try:
            with open(f"/proc/{name}/comm", "rb") as f:
                comm = f.read().strip()
            if comm in (b"obs", b"cs2"):
                found.add(comm.decode())
            with open(f"/proc/{name}/cmdline", "rb") as f:
                cmd = f.read()
        except OSError:
            continue
        if b".exe" in cmd.lower() and WOW_EXE.search(cmd.replace(b"\0", b" ").decode("utf-8", "replace")):
            found.add("wow")
    _processes = (now, frozenset(found))
    return _processes[1]


def obs_running(max_age=0.0):
    return "obs" in processes(max_age)


def ws_settings():
    try:
        return json.loads(WS_CONFIG.read_text())
    except (OSError, ValueError):
        return {}


def enable_websocket():
    """Turn on OBS's websocket server (with a password). Only while OBS is closed –
    OBS writes its own settings back when it quits."""
    if obs_running():
        return False
    data = ws_settings()
    data.setdefault("alerts_enabled", False)
    data.setdefault("first_load", False)
    data.setdefault("server_port", 4455)
    data["server_enabled"] = True
    data["auth_required"] = True
    if not data.get("server_password"):
        data["server_password"] = secrets.token_urlsafe(12)
    WS_CONFIG.parent.mkdir(parents=True, exist_ok=True)
    WS_CONFIG.write_text(json.dumps(data, indent=2) + "\n")
    return True


SESSION_VARS = ("WAYLAND_DISPLAY", "DISPLAY", "XAUTHORITY", "XDG_SESSION_TYPE", "XDG_CURRENT_DESKTOP",
                "XDG_SESSION_DESKTOP", "QT_QPA_PLATFORMTHEME", "QT_WAYLAND_RECONNECT")
def session_env():
    """The desktop session's environment now – the service may have started before Plasma told
    systemd about the screen (12 Oct, the same thing crashed goblin graph's window)."""
    env = dict(os.environ)
    try:
        out = subprocess.run(["systemctl", "--user", "show-environment"], capture_output=True,
                             text=True, timeout=5).stdout
        for line in out.splitlines():
            key, _, value = line.partition("=")
            if key in SESSION_VARS:
                env[key] = value
    except Exception:
        pass
    return env


def start_obs():
    """Start OBS hidden in the system tray, with our profile and scenes. Returns an
    error text, or "" when it was started (or already running)."""
    if not obs_installed():
        return "OBS är inte installerat. Installera det i GOBLINCAKES Config → Program."
    if obs_running():
        return ""
    enable_websocket()
    write_encoder_file(load_config())
    args = ["flatpak", "run", OBS_APP, "--disable-shutdown-check"]
    if screen_chosen():
        args.append("--minimize-to-tray")  # until then visible: KDE only asks which screen
                                           # to record when OBS's window is shown
    names = obs_names()
    if OBS_NAME in names["profiles"]:
        args += ["--profile", OBS_NAME]
    if OBS_NAME in names["collections"]:
        args += ["--collection", OBS_NAME]
    subprocess.Popen(args, env=session_env(), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)
    return ""


def screen_chosen():
    """Has KDE been told which screen OBS may record (a restore token in our scenes)?"""
    try:
        scenes = json.loads((OBS_CONFIG / "basic/scenes" / f"{OBS_NAME}.json").read_text())
    except (OSError, ValueError):
        return False
    return any(src.get("name") == "Skärm" and src.get("settings", {}).get("RestoreToken")
               for src in scenes.get("sources", []))


def screen_chosen_live(obs):
    try:
        return bool(obs.call("GetInputSettings", {"inputName": "Skärm"})["inputSettings"].get("RestoreToken"))
    except OBSError:
        return False


SCREEN_STATE = re.compile(r'^(\d\d):(\d\d):(\d\d)\.\d+: \[pipewire\] Stream \S+ state: "(\w+)"')


def obs_log_lines():
    """The last 128 kB of OBS's newest log (P2, 11 Nov: the whole file was read every few seconds while a game
    runs, and it grows during a raid night) – the lines looked for are always near the end."""
    logs = sorted((OBS_CONFIG / "logs").glob("*.txt"), key=lambda p: p.stat().st_mtime)
    if not logs:
        return None, []
    try:
        with open(logs[-1], "rb") as f:
            f.seek(max(0, f.seek(0, 2) - 128 * 1024))
            return logs[-1], f.read().decode("utf-8", "replace").splitlines()
    except OSError:
        return None, []


def screen_stalled():
    """Has OBS's screen capture stopped getting pictures? When the screens go away for a
    moment (sleep, switched off) KWin pauses the stream and it never comes back – the
    video stays on the last picture of the desktop. Seen in OBS's newest log: the last
    state of the screen stream is "paused" (and has been for 10 s)."""
    _log, lines = obs_log_lines()
    for line in reversed(lines):
        m = SCREEN_STATE.match(line)
        if m:
            if m[4] != "paused":
                return False
            t = time.localtime()
            age = (t.tm_hour * 3600 + t.tm_min * 60 + t.tm_sec
                   - (int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3]))) % 86400
            return age > 10
    return False


def screen_asking():
    """Does KDE ask which screen to record although a choice is saved? Seen 29 Oct, twice, at
    OBS's first start after a login: the portal's stream said "target not found" and the
    choice box came up; the next start picked the screen by itself in 10 ms. The newest log's
    name when it has asked for > 4 s without "source selected", else ""."""
    if not screen_chosen():
        return ""
    log_file, lines = obs_log_lines()
    asked = next((line for line in reversed(lines) if "[pipewire] Asking for" in line
                  or "[pipewire] source selected" in line), "")
    m = re.match(r"^(\d\d):(\d\d):(\d\d)", asked)
    if not m or "Asking for" not in asked:
        return ""
    t = time.localtime()
    age = (t.tm_hour * 3600 + t.tm_min * 60 + t.tm_sec - (int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3]))) % 86400
    return log_file.name if age > 4 else ""


def pick_screen(obs):
    """Open KDE's screen choice for OBS (the source's Select button)."""
    obs.call("PressInputPropertiesButton", {"inputName": "Skärm", "propertyName": "Reload"}, check=False)


def stop_obs(wait=30):
    """Close OBS (it saves its settings) and wait until it is gone."""
    subprocess.run(["pkill", "-TERM", "-x", "obs"], capture_output=True)
    end = time.time() + wait
    while obs_running() and time.time() < end:
        time.sleep(0.25)
    return not obs_running()


def restart_obs():
    """OBS again, hidden – for a new encoder/quality, written while it is closed. The
    screen choice is remembered."""
    stop_obs()
    write_encoder_file(load_config())
    return start_obs()


def obs_names():
    """Profiles and scene collections that exist on disk."""
    profiles = [p.name for p in (OBS_CONFIG / "basic/profiles").glob("*") if p.is_dir()]
    collections = [p.stem for p in (OBS_CONFIG / "basic/scenes").glob("*.json")]
    return {"profiles": profiles, "collections": collections}


def vaapi_device():
    """The render node of an AMD or Intel graphics card (VAAPI), "" when there is none –
    on a laptop with two cards the AMD one first."""
    found = []
    for node in sorted(Path("/sys/class/drm").glob("renderD*")):
        try:
            driver = (node / "device/driver").resolve().name
        except OSError:
            continue
        if driver in ("amdgpu", "radeon", "i915", "xe"):
            found.append((0 if driver in ("amdgpu", "radeon") else 1, f"/dev/dri/{node.name}"))
    return min(found)[1] if found else ""


def obs_encoders():
    """Codecs OBS can record with on this computer, from OBS's latest log: Nvidia's NVENC,
    else VAAPI (AMD and Intel – OBS logs "FFmpeg VAAPI H264 encoding supported" at start),
    else only x264 on the processor."""
    logs = sorted((OBS_CONFIG / "logs").glob("*.txt"), key=lambda p: p.stat().st_mtime)
    text = logs[-1].read_text(errors="replace") if logs else ""
    nvenc = "obs_nvenc_h264_tex" in text or "jim_nvenc" in text
    if nvenc:
        family = "nvenc"
        found = {"h264": True, "hevc": "obs_nvenc_hevc_tex" in text, "av1": "AV1 supported: true" in text}
    else:
        family = "vaapi"
        found = {c: bool(re.search(rf"VAAPI {name} encoding supported", text))
                 for c, name in (("h264", "H264"), ("hevc", "HEVC"), ("av1", "AV1"))}
        if not any(found.values()) or not vaapi_device():
            family, found = "", {"h264": False, "hevc": False, "av1": False}
    found["x264"] = True
    return {"hardware": bool(family), "family": family, "codecs": found, "known": bool(text)}


class OBSError(Exception):
    pass


class OBS:
    """A small obs-websocket 5 client using only the standard library."""

    def __init__(self, host="127.0.0.1", port=None, password=None, timeout=5):
        ws = ws_settings()
        self.host = host
        self.port = port or ws.get("server_port", 4455)
        self.password = password if password is not None else ws.get("server_password", "")
        self.timeout = timeout
        self.sock = None
        self.buf = b""
        self.next_id = 0

    # --- websocket framing
    def _recv_exact(self, n):
        while len(self.buf) < n:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise OBSError("OBS stängde anslutningen")
            self.buf += chunk
        data, self.buf = self.buf[:n], self.buf[n:]
        return data

    def _send_frame(self, opcode, payload):
        head = bytes([0x80 | opcode])
        n = len(payload)
        if n < 126:
            head += bytes([0x80 | n])
        elif n < 65536:
            head += bytes([0x80 | 126]) + struct.pack("!H", n)
        else:
            head += bytes([0x80 | 127]) + struct.pack("!Q", n)
        mask = os.urandom(4)
        body = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
        self.sock.sendall(head + mask + body)

    def _recv_message(self):
        parts = []
        while True:
            b1, b2 = self._recv_exact(2)
            fin, opcode = b1 & 0x80, b1 & 0x0F
            n = b2 & 0x7F
            if n == 126:
                n = struct.unpack("!H", self._recv_exact(2))[0]
            elif n == 127:
                n = struct.unpack("!Q", self._recv_exact(8))[0]
            mask = self._recv_exact(4) if b2 & 0x80 else None
            payload = self._recv_exact(n)
            if mask:
                payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
            if opcode == 0x8:
                raise OBSError("OBS stängde anslutningen")
            if opcode == 0x9:
                self._send_frame(0xA, payload)
                continue
            if opcode == 0xA:
                continue
            parts.append(payload)
            if fin:
                return json.loads(b"".join(parts).decode())

    def _send(self, op, d):
        self._send_frame(0x1, json.dumps({"op": op, "d": d}).encode())

    # --- obs-websocket protocol
    def connect(self):
        try:
            self.sock = socket.create_connection((self.host, self.port), self.timeout)
        except OSError as e:
            raise OBSError("OBS fjärrstyrning svarar inte") from e
        self.sock.settimeout(self.timeout)
        key = base64.b64encode(os.urandom(16)).decode()
        self.sock.sendall((
            f"GET / HTTP/1.1\r\nHost: {self.host}:{self.port}\r\nUpgrade: websocket\r\n"
            f"Connection: Upgrade\r\nSec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n"
            "Sec-WebSocket-Protocol: obswebsocket.json\r\n\r\n").encode())
        while b"\r\n\r\n" not in self.buf:
            chunk = self.sock.recv(4096)
            if not chunk:
                raise OBSError("OBS svarade inte")
            self.buf += chunk
        head, self.buf = self.buf.split(b"\r\n\r\n", 1)
        if b" 101 " not in head.split(b"\r\n")[0]:
            raise OBSError("OBS fjärrstyrning svarade fel")
        hello = self._recv_message()["d"]
        ident = {"rpcVersion": 1, "eventSubscriptions": 0}
        auth = hello.get("authentication")
        if auth:
            secret = base64.b64encode(hashlib.sha256((self.password + auth["salt"]).encode()).digest())
            ident["authentication"] = base64.b64encode(
                hashlib.sha256(secret + auth["challenge"].encode()).digest()).decode()
        self._send(1, ident)
        try:
            msg = self._recv_message()
        except OBSError as e:
            raise OBSError("Fel lösenord till OBS fjärrstyrning") from e
        if msg.get("op") != 2:
            raise OBSError("OBS godkände inte anslutningen")
        return self

    def close(self):
        if self.sock:
            try:
                self._send_frame(0x8, b"")
                self.sock.close()
            except OSError:
                pass
            self.sock = None

    def call(self, request, data=None, check=True):
        self.next_id += 1
        rid = str(self.next_id)
        d = {"requestType": request, "requestId": rid}
        if data is not None:
            d["requestData"] = data
        self._send(6, d)
        while True:
            msg = self._recv_message()
            if msg.get("op") == 7 and msg["d"].get("requestId") == rid:
                st = msg["d"]["requestStatus"]
                if check and not st.get("result"):
                    raise OBSError(f"{request}: {st.get('comment') or st.get('code')}")
                return msg["d"].get("responseData") or {}

    def __enter__(self):
        return self.connect()

    def __exit__(self, *exc):
        self.close()


def setup_obs(obs, cfg):
    """Make OBS ready: our profile and scene collection (made once, the user's own are
    left alone), screen capture, the game and Discord on their own audio tracks, and
    the settings from GoblinRecorder. Returns a list of what was done."""
    done = []
    if obs.call("GetRecordStatus").get("outputActive"):
        return done  # never touch OBS while it records
    profiles = obs.call("GetProfileList")
    if OBS_NAME not in profiles["profiles"]:
        obs.call("CreateProfile", {"profileName": OBS_NAME})
        done.append("profil")
    elif profiles["currentProfileName"] != OBS_NAME:
        obs.call("SetCurrentProfile", {"profileName": OBS_NAME})
    collections = obs.call("GetSceneCollectionList")
    if OBS_NAME not in collections["sceneCollections"]:
        obs.call("CreateSceneCollection", {"sceneCollectionName": OBS_NAME})
        done.append("scener")
    elif collections["currentSceneCollectionName"] != OBS_NAME:
        obs.call("SetCurrentSceneCollection", {"sceneCollectionName": OBS_NAME})
        time.sleep(1)

    scenes = [s["sceneName"] for s in obs.call("GetSceneList")["scenes"]]
    if OBS_NAME not in scenes:
        obs.call("CreateScene", {"sceneName": OBS_NAME})
    obs.call("SetCurrentProgramScene", {"sceneName": OBS_NAME})
    for old in scenes:
        if old != OBS_NAME and not obs.call("GetSceneItemList", {"sceneName": old})["sceneItems"]:
            obs.call("RemoveScene", {"sceneName": old}, check=False)  # OBS's empty "Scen"

    inputs = {i["inputName"]: i["inputKind"] for i in obs.call("GetInputList")["inputs"]}
    if "Skärm" not in inputs:
        # KDE asks once which screen OBS may record; OBS remembers the answer
        obs.call("CreateInput", {"sceneName": OBS_NAME, "inputName": "Skärm",
                                 "inputKind": "pipewire-screen-capture-source",
                                 "inputSettings": {"ShowCursor": True}})
        done.append("skärmfångst")
        pick_screen(obs)
    if audio_plugin_installed():
        for a in AUDIO_INPUTS:
            if a["name"] not in inputs:
                obs.call("CreateInput", {"sceneName": OBS_NAME, "inputName": a["name"],
                                         "inputKind": "pipewire_audio_application_capture",
                                         "inputSettings": {"TargetName": a["target"]}})
                done.append(a["name"])
            obs.call("SetInputAudioTracks", {"inputName": a["name"], "inputAudioTracks":
                     {str(t): t in a["tracks"] for t in range(1, 7)}}, check=False)
    # The desktop/mic sources OBS makes by itself would mix everything into the video
    special = obs.call("GetSpecialInputs")
    for key, name in special.items():
        if name:
            obs.call("SetInputAudioTracks", {"inputName": name, "inputAudioTracks":
                     {str(t): False for t in range(1, 7)}}, check=False)
    if apply_settings(obs, cfg) == "restart":
        done.append("restart")
    return done


QUALITY_MBIT = {"high": 25, "normal": 10, "small": 5}  # HEVC/AV1 at 60 fps
# "best" (15 Oct, the user: Hög looked a bit rough): constant quality instead of a bitrate – as
# many bits as each picture needs (raid effects take a lot), near what the eye can tell apart.
# The level per encoder family; lower = finer. The size follows what happens on screen.
# 22 = Warcraft Recorder's "Ultra" (17 Oct, the user: +14 on 18 was 11.8 GB for 29 min ≈ 56 Mbit/s).
# Measured on a minute of that key (HEVC NVENC, VMAF against the 18 film): 18 → 98.0, 21 → 97.2,
# 23 → 96.5, Hög (VBR 25 Mbit) 97.2 – about 40 % smaller than 18 for a difference hard to see.
BEST_QP = {"nvenc": 22, "vaapi": 22, "x264": 22}


def encoder_settings(cfg, codec, family="nvenc"):
    """OBS's recording encoder (advanced output mode): which encoder, and its settings –
    a bitrate from the quality choice. H.264 needs more than HEVC for the same picture,
    30 fps less than 60."""
    if cfg.get("quality") == "best":
        return best_encoder_settings(cfg, codec, family)
    mbit = QUALITY_MBIT.get(cfg.get("quality"), 10)
    if codec in ("h264", "x264"):
        mbit *= 1.5
    if int(cfg["fps"]) <= 30:
        mbit *= 0.7
    kbit = int(mbit * 1000)
    if codec == "x264":
        return "obs_x264", {"rate_control": "VBR", "bitrate": kbit, "preset": "veryfast", "keyint_sec": 2}
    if family == "vaapi":  # AMD and Intel
        name = {"h264": "ffmpeg_vaapi", "hevc": "hevc_ffmpeg_vaapi", "av1": "av1_ffmpeg_vaapi"}[codec]
        return name, {"vaapi_device": vaapi_device(), "rate_control": "VBR", "bitrate": kbit,
                      "maxrate": int(kbit * 1.5), "keyint_sec": 2, "bf": 0}
    name = {"h264": "obs_nvenc_h264_tex", "hevc": "obs_nvenc_hevc_tex", "av1": "obs_nvenc_av1_tex"}[codec]
    return name, {"rate_control": "VBR", "bitrate": kbit, "max_bitrate": int(kbit * 1.5),
                  "preset2": "p5", "tune": "hq", "multipass": "qres", "keyint_sec": 2, "bf": 2}


def best_encoder_settings(cfg, codec, family):
    if codec == "x264":
        return "obs_x264", {"rate_control": "CRF", "crf": BEST_QP["x264"], "preset": "veryfast", "keyint_sec": 2}
    if family == "vaapi":
        name = {"h264": "ffmpeg_vaapi", "hevc": "hevc_ffmpeg_vaapi", "av1": "av1_ffmpeg_vaapi"}[codec]
        return name, {"vaapi_device": vaapi_device(), "rate_control": "CQP", "qp": BEST_QP["vaapi"],
                      "keyint_sec": 2, "bf": 0}
    name = {"h264": "obs_nvenc_h264_tex", "hevc": "obs_nvenc_hevc_tex", "av1": "obs_nvenc_av1_tex"}[codec]
    return name, {"rate_control": "CQP", "cqp": BEST_QP["nvenc"], "preset2": "p5", "tune": "hq",
                  "multipass": "qres", "keyint_sec": 2, "bf": 2}


def profile_dir():
    return OBS_CONFIG / "basic/profiles" / OBS_NAME


def write_encoder_file(cfg):
    """recordEncoder.json in our OBS profile – only while OBS is closed (OBS reads it at
    start and writes its own copy when it quits)."""
    enc = obs_encoders()
    codec = pick_codec(cfg, enc)
    _, settings = encoder_settings(cfg, codec, enc.get("family") or "nvenc")
    d = profile_dir()
    if d.is_dir():
        (d / "recordEncoder.json").write_text(json.dumps(settings))


def pick_codec(cfg, enc):
    return cfg["codec"] if enc["codecs"].get(cfg["codec"]) or not enc["known"] else (
        "h264" if enc["hardware"] else "x264")


def apply_settings(obs, cfg):
    """Folder, fps, encoder and quality from GoblinRecorder into OBS (not while recording).
    Returns "restart" when OBS must be restarted for them to work (OBS builds the
    recording encoder when it starts – a change while it runs makes the next recording
    fail with "NVENC … update your drivers"), False while recording."""
    if obs.call("GetRecordStatus").get("outputActive"):
        return False
    folder = Path(cfg["folder"])
    folder.mkdir(parents=True, exist_ok=True)
    enc = obs_encoders()
    codec = pick_codec(cfg, enc)
    encoder, settings = encoder_settings(cfg, codec, enc.get("family") or "nvenc")
    params = [
        ("Output", "Mode", "Advanced"),
        ("Output", "FilenameFormatting", "%CCYY-%MM-%DD %hh-%mm-%ss"),
        ("AdvOut", "RecType", "Standard"),
        ("AdvOut", "RecFilePath", str(folder)),
        ("AdvOut", "RecFormat2", "hybrid_mp4"),  # MP4 that survives a crash
        ("AdvOut", "RecEncoder", encoder),
        ("AdvOut", "RecTracks", "1" if only_game(cfg) else "7"),  # track 1, or tracks 1–3 (per game: audio_for_game)
        ("AdvOut", "RecUseRescale", "false"),
        ("AdvOut", "RecRB", "false"),
    ]
    restart = False
    for cat, name, value in params:
        now = obs.call("GetProfileParameter", {"parameterCategory": cat, "parameterName": name}).get("parameterValue")
        if now == value:
            continue
        obs.call("SetProfileParameter", {"parameterCategory": cat, "parameterName": name,
                                         "parameterValue": value})
        restart = restart or name in ("Mode", "RecEncoder", "RecFormat2", "RecTracks", "RecType")
    try:
        current = json.loads((profile_dir() / "recordEncoder.json").read_text())
    except (OSError, ValueError):
        current = {}
    if any(current.get(k) != v for k, v in settings.items()):
        restart = True  # the file is written while OBS is closed, see restart_obs
    video = obs.call("GetVideoSettings")
    fps = int(cfg["fps"])
    w, h = main_screen_size() or (video["baseWidth"], video["baseHeight"])
    want = {"fpsNumerator": fps, "fpsDenominator": 1, "baseWidth": w, "baseHeight": h,
            "outputWidth": w, "outputHeight": h}  # the screen's own size – a new profile says 720p
    if any(video.get(k) != v for k, v in want.items()):
        obs.call("SetVideoSettings", want, check=False)
    fit_screen(obs, w, h)
    set_audio(obs, cfg)
    set_overlays(obs, cfg, w, h)
    return "restart" if restart else True


OVERLAY_PREFIX = "Dölj "


def set_overlays(obs, cfg, w, h):
    """Images or black boxes on top of the screen in OBS's scene, with an optional text –
    they hide parts of the picture in the video only, never on your screen. Names
    "Dölj 1", "Dölj 1 text", "Dölj 2" …"""
    wanted = {}  # name → (kind, settings, rect as pixels, fit)
    for i, ov in enumerate(cfg.get("overlays") or [], 1):
        rect = (round(ov["x"] * w), round(ov["y"] * h), max(round(ov["w"] * w), 2), max(round(ov["h"] * h), 2))
        kind = overlay_kind(ov)
        wanted[f"{OVERLAY_PREFIX}{i}"] = (kind, {"file": ov["file"], "unload": False} if kind == "image_source"
                                          else {"color": 0xFF000000, "width": 16, "height": 16}, rect, False)
        if (ov.get("text") or "").strip():
            wanted[f"{OVERLAY_PREFIX}{i} text"] = ("text_ft2_source_v2", {
                "text": ov["text"].strip(), "font": {"face": "IBM Plex Sans", "style": "SemiBold", "size": 96, "flags": 1},
                "color1": 0xFFF5ECE6, "color2": 0xFFF5ECE6, "outline": False, "drop_shadow": False}, rect, True)
    inputs = {i["inputName"]: i["inputKind"] for i in obs.call("GetInputList")["inputs"]}
    for name, kind in inputs.items():
        if name.startswith(OVERLAY_PREFIX) and (name not in wanted or wanted[name][0] != kind):
            obs.call("RemoveInput", {"inputName": name}, check=False)
    gone = [n for n in inputs if n.startswith(OVERLAY_PREFIX) and (n not in wanted or wanted[n][0] != inputs[n])]
    for _ in range(20):  # OBS removes them a moment after answering
        left = {i["inputName"] for i in obs.call("GetInputList")["inputs"]}
        if not left.intersection(gone):
            break
        time.sleep(0.1)
    for name, (kind, settings, (x, y, bw, bh), fit) in wanted.items():
        if name in inputs and inputs[name] == kind:
            obs.call("SetInputSettings", {"inputName": name, "inputSettings": settings})
        else:
            obs.call("CreateInput", {"sceneName": OBS_NAME, "inputName": name, "inputKind": kind,
                                     "inputSettings": settings})
        item = obs.call("GetSceneItemId", {"sceneName": OBS_NAME, "sourceName": name})["sceneItemId"]
        if fit:  # text: as large as fits, centred, with some air around it
            pad = min(bw, bh) * 0.12
            tr = {"positionX": x + bw / 2, "positionY": y + bh / 2, "alignment": 0,
                  "boundsType": "OBS_BOUNDS_SCALE_INNER", "boundsAlignment": 0,
                  "boundsWidth": max(bw - 2 * pad, 2), "boundsHeight": max(bh - 2 * pad, 2)}
        else:
            tr = {"positionX": x, "positionY": y, "alignment": 5, "boundsType": "OBS_BOUNDS_STRETCH",
                  "boundsAlignment": 0, "boundsWidth": bw, "boundsHeight": bh}
        obs.call("SetSceneItemTransform", {"sceneName": OBS_NAME, "sceneItemId": item, "sceneItemTransform": tr})
        top = len(obs.call("GetSceneItemList", {"sceneName": OBS_NAME})["sceneItems"]) - 1
        obs.call("SetSceneItemIndex", {"sceneName": OBS_NAME, "sceneItemId": item, "sceneItemIndex": top})


def overlays_for_game(obs, cfg, game):
    """Each box can be off in a game (22 Oct, the user's wish: not in CS2) – shown or hidden in
    OBS's scene when a recording starts. game None (the test) = all of them."""
    for i, ov in enumerate(cfg.get("overlays") or [], 1):
        on = game is None or game in (ov.get("games") or ["wow", "cs2"])
        for name in (f"{OVERLAY_PREFIX}{i}", f"{OVERLAY_PREFIX}{i} text"):
            try:
                item = obs.call("GetSceneItemId", {"sceneName": OBS_NAME, "sourceName": name})["sceneItemId"]
            except OBSError:
                continue  # no text in this box
            obs.call("SetSceneItemEnabled", {"sceneName": OBS_NAME, "sceneItemId": item,
                                             "sceneItemEnabled": on}, check=False)


def overlay_kind(ov):
    return "image_source" if ov.get("file") else "color_source_v3"


def add_overlay_image(src):
    """Copy an image into GoblinRecorder's own folder (stays when the original moves)."""
    OVERLAY_DIR.mkdir(parents=True, exist_ok=True)
    src = Path(src)
    dest = OVERLAY_DIR / f"{secrets.token_hex(4)}{src.suffix.lower()}"
    shutil.copyfile(src, dest)
    return str(dest)


def remove_unused_overlay_images(cfg):
    used = {ov.get("file") for ov in cfg.get("overlays") or []}
    for f in OVERLAY_DIR.glob("*"):
        if str(f) not in used:
            try:
                f.unlink()
            except OSError:
                pass


def preview_image(obs, width=960):
    """The screen OBS records right now, without our boxes, as a data: URL (for the
    window's overlay editor)."""
    return obs.call("GetSourceScreenshot", {"sourceName": "Skärm", "imageFormat": "jpg",
                                            "imageWidth": width, "imageCompressionQuality": 80})["imageData"]


MIC = "Mikrofon"
# A noise gate after RNNoise (12 Oct, the user's breathing was heard a lot): the microphone
# closes below speech. Normal = OBS's own defaults; strong for a sensitive microphone.
MIC_GATES = {"normal": {"open_threshold": -26.0, "close_threshold": -32.0},
             "strong": {"open_threshold": -20.0, "close_threshold": -26.0}}
MIC_GATE = "Brusspärr"
# Against the keyboard (16 Oct, the user: "Stäng mellan orden" let the keys through loud, "Stäng
# mer" cut the words): the gate opens on the peak level, and a key click is short but loud. OBS's
# expander as a gate instead, on the RMS level – speech is loud for a while, a click too short to
# lift it (the 30 ms attack smooths it further) – so the threshold can stay low enough for the
# words. On the filter "Tangentspärr", the gate is off then.
MIC_KEYS = "Tangentspärr"
MIC_KEYS_SETTINGS = {"presets": "gate", "detector": "RMS", "ratio": 10.0, "threshold": -32.0,
                     "attack_time": 30, "release_time": 200, "output_gain": 0.0}


def game_fps(cfg, game="wow"):
    return int(cfg.get("cs2Fps", 30) if game == "cs2" else cfg["fps"])


def for_game(cfg, game):
    """The settings with this game's fps and quality in "fps"/"quality" – what OBS is set up with.
    The quality lives in the encoder, which OBS builds when it starts: a change needs a restart."""
    if game != "cs2":
        return cfg
    return dict(cfg, fps=game_fps(cfg, game), quality=cfg.get("cs2Quality", "high"))


def audio_for_game(obs, cfg, game):
    """Just before a recording starts: fps, the tracks and Discord/your microphone the way they are
    chosen for this game (OBS reads RecTracks when the recording starts – no restart; the fps
    can change while nothing is recording)."""
    video = obs.call("GetVideoSettings")
    fps = game_fps(cfg, game)
    if (video.get("fpsNumerator"), video.get("fpsDenominator")) != (fps, 1):
        obs.call("SetVideoSettings", {"fpsNumerator": fps, "fpsDenominator": 1}, check=False)
    obs.call("SetProfileParameter", {"parameterCategory": "AdvOut", "parameterName": "RecTracks",
                                     "parameterValue": "1" if only_game(cfg, game) else "7"})
    set_audio(obs, cfg, game)


def set_audio(obs, cfg, game="wow"):
    """Your microphone (the system's default one, with RNNoise noise suppression and a noise
    gate against breathing – or the expander against the keyboard) on tracks
    1 and 3, and the game sound boosted – a limiter keeps it from clipping. Works while
    OBS runs."""
    inputs = {i["inputName"] for i in obs.call("GetInputList")["inputs"]}
    if MIC not in inputs:
        obs.call("CreateInput", {"sceneName": OBS_NAME, "inputName": MIC, "inputKind": "pulse_input_capture",
                                 "inputSettings": {"device_id": "default"}})
    filters = {f["filterName"] for f in obs.call("GetSourceFilterList", {"sourceName": MIC})["filters"]}
    if "Brusreducering" not in filters:
        obs.call("CreateSourceFilter", {"sourceName": MIC, "filterName": "Brusreducering",
                                        "filterKind": "noise_suppress_filter_v2",
                                        "filterSettings": {"method": "rnnoise"}}, check=False)
    mode = cfg.get("micGate", "normal")
    gate = MIC_GATES.get(mode)
    settings = dict(gate or MIC_GATES["normal"], attack_time=25, hold_time=200, release_time=150)
    if MIC_GATE not in filters:
        obs.call("CreateSourceFilter", {"sourceName": MIC, "filterName": MIC_GATE, "filterKind": "noise_gate_filter",
                                        "filterSettings": settings}, check=False)
    else:
        obs.call("SetSourceFilterSettings", {"sourceName": MIC, "filterName": MIC_GATE,
                                             "filterSettings": settings}, check=False)
    obs.call("SetSourceFilterEnabled", {"sourceName": MIC, "filterName": MIC_GATE,
                                        "filterEnabled": gate is not None}, check=False)
    if MIC_KEYS not in filters:
        obs.call("CreateSourceFilter", {"sourceName": MIC, "filterName": MIC_KEYS, "filterKind": "expander_filter",
                                        "filterSettings": MIC_KEYS_SETTINGS}, check=False)
    else:
        obs.call("SetSourceFilterSettings", {"sourceName": MIC, "filterName": MIC_KEYS,
                                             "filterSettings": MIC_KEYS_SETTINGS}, check=False)
    obs.call("SetSourceFilterEnabled", {"sourceName": MIC, "filterName": MIC_KEYS,
                                        "filterEnabled": mode == "keys"}, check=False)
    on = bool(cfg.get("mic", True)) and not only_game(cfg, game)
    obs.call("SetInputAudioTracks", {"inputName": MIC, "inputAudioTracks":
             {str(t): on and t in (1, 3) for t in range(1, 7)}})
    if "Discord-ljud" in inputs:
        obs.call("SetInputAudioTracks", {"inputName": "Discord-ljud", "inputAudioTracks":
                 {str(t): not only_game(cfg, game) and t in (1, 3) for t in range(1, 7)}}, check=False)
    if "WoW-ljud" in inputs:
        boost = float(cfg.get("gameBoost", 12))
        obs.call("SetInputVolume", {"inputName": "WoW-ljud", "inputVolumeDb": boost})
        filters = {f["filterName"] for f in obs.call("GetSourceFilterList", {"sourceName": "WoW-ljud"})["filters"]}
        if "Spärr" not in filters:
            obs.call("CreateSourceFilter", {"sourceName": "WoW-ljud", "filterName": "Spärr",
                                            "filterKind": "limiter_filter",
                                            "filterSettings": {"threshold": -3.0, "release_time": 60}}, check=False)


def main_screen_size():
    """Width and height of the main screen (priority 1 in the display settings)."""
    try:
        out = subprocess.run(["kscreen-doctor", "-j"], capture_output=True, text=True, timeout=10).stdout
        screens = [o for o in json.loads(out)["outputs"] if o.get("enabled", True) and o.get("connected", True)]
    except (OSError, ValueError, KeyError, subprocess.TimeoutExpired):
        return None
    if not screens:
        return None
    main = min(screens, key=lambda o: o.get("priority") or 99)
    mode = next((m for m in main["modes"] if m["id"] == main["currentModeId"]), None)
    size = (mode or {}).get("size") or main.get("size")
    return (size["width"], size["height"]) if size else None


def fit_screen(obs, w, h):
    """The screen capture fills the whole video, whatever screen is picked."""
    for item in obs.call("GetSceneItemList", {"sceneName": OBS_NAME})["sceneItems"]:
        if item["sourceName"] == "Skärm":
            obs.call("SetSceneItemTransform", {"sceneName": OBS_NAME, "sceneItemId": item["sceneItemId"],
                     "sceneItemTransform": {"positionX": 0, "positionY": 0, "boundsType": "OBS_BOUNDS_SCALE_INNER",
                                            "boundsWidth": w, "boundsHeight": h, "boundsAlignment": 0}},
                     check=False)


# ---------------------------------------------------------------- the combat log

LINE = re.compile(r"^(\d+)/(\d+)/(\d{4}) (\d+):(\d+):(\d+)\.(\d+)  ([A-Z_]+),(.*)$")


def split_args(rest):
    """WoW's comma separated values; quoted strings may contain commas."""
    out, cur, quoted = [], [], False
    for ch in rest:
        if ch == '"':
            quoted = not quoted
        elif ch == "," and not quoted:
            out.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    out.append("".join(cur))
    return out


def parse_line(line):
    m = LINE.match(line)
    if not m:
        return None
    mo, d, y, h, mi, s, frac, event, rest = m.groups()
    t = datetime(int(y), int(mo), int(d), int(h), int(mi), int(s)).timestamp()
    t += int(frac) / 10 ** len(frac)
    return t, event, rest


def log_dirs():
    return [Path(p) for p in glob.glob(str(WOW_LOGS / "*/Logs"))]


def newest_log():
    files = []
    for d in log_dirs():
        files += d.glob("WoWCombatLog*.txt")
    return max(files, key=lambda p: p.stat().st_mtime) if files else None


def wow_running(max_age=0.0):
    if os.environ.get("GOBLINCAKES_RECORDER_WOW"):  # tests: pretend WoW runs
        return True
    # Started from Battle.net the game is "Z:\\…\\_retail_\\WoW.exe" – backslashes and a capital W (7 Nov: no
    # recording since the user began starting it that way; the Steam shortcut gave "/_retail_/Wow.exe")
    return "wow" in processes(max_age)


# ---------------------------------------------------------------- Counter-Strike 2
# CS2 has no combat log; it sends its game state itself (Valve's Game State Integration):
# a file gamestate_integration_*.cfg in the game's cfg folder – Valve's intended way, the
# user's decision 22 Oct – makes CS2 POST JSON to us on every change. As a player you
# only get your own data (after your death: the player you watch – compare the steamid).

CS2_PORT = 37730
CS2_CFG = "gamestate_integration_goblincakes.cfg"
CS2_OLD_TEST = "gamestate_integration_goblincake.cfg"  # the probe of 17 Oct (port 3000)
CS2_MODES = {"competitive": "Competitive", "scrimcomp2v2": "Wingman", "casual": "Casual",
             "deathmatch": "Deathmatch"}  # GSI's map.mode → the name on the video; Premier is "competitive" too
STEAM_ROOTS = [HOME / ".local/share/Steam", HOME / ".steam/steam",
               HOME / ".var/app/com.valvesoftware.Steam/.local/share/Steam"]


def steam_libraries():
    """Every Steam library folder (the Steam roots and those in libraryfolders.vdf)."""
    libraries = []
    for root in STEAM_ROOTS:
        libraries.append(root)
        try:
            text = (root / "steamapps/libraryfolders.vdf").read_text(errors="replace")
        except OSError:
            continue
        libraries += [Path(p.replace("\\\\", "\\")) for p in re.findall(r'"path"\s+"([^"]+)"', text)]
    return list(dict.fromkeys(libraries))


def cs2_cfg_dir():
    """The game's cfg folder in whichever Steam library CS2 is in, or None."""
    for lib in steam_libraries():
        d = lib / "steamapps/common/Counter-Strike Global Offensive/game/csgo/cfg"
        if d.is_dir():
            return d
    return None


def cs2_token():
    """CS2 sends this with every message – what else posts to the port is not listened to.
    Made once and kept in recorder.json (read fresh: the window and the service share it)."""
    cfg = load_config()
    if not cfg.get("cs2Token"):
        cfg["cs2Token"] = secrets.token_hex(16)
        save_config(cfg)
    return cfg["cs2Token"]


def cs2_cfg_text(token):
    return f'''"GOBLINCAKES GoblinRecorder"
{{
    "uri" "http://127.0.0.1:{CS2_PORT}"
    "timeout" "5.0"
    "buffer" "0"
    "throttle" "0.1"
    "heartbeat" "10.0"
    "auth"
    {{
        "token" "{token}"
    }}
    "data"
    {{
        "provider" "1"
        "map" "1"
        "round" "1"
        "player_id" "1"
        "player_state" "1"
        "player_match_stats" "1"
    }}
}}
'''


def cs2_state():
    """nogame = CS2 not found, off = not connected, on = connected, old = our file but
    another token (a new config) – connect again."""
    d = cs2_cfg_dir()
    if not d:
        return "nogame"
    try:
        text = (d / CS2_CFG).read_text()
    except OSError:
        return "off"
    return "on" if f'"token" "{cs2_token()}"' in text else "old"


def cs2_connect():
    """Puts our file in CS2's cfg folder (and takes away the probe's). An error text or ""."""
    d = cs2_cfg_dir()
    if not d:
        return "Hittar inte Counter-Strike 2 i Steam-biblioteken."
    try:
        (d / CS2_CFG).write_text(cs2_cfg_text(cs2_token()))
        old = d / CS2_OLD_TEST
        if old.exists() and "GOBLINCAKES test" in old.read_text(errors="replace"):
            old.unlink()
    except OSError as e:
        return f"Kunde inte skriva filen: {e}"
    return ""


def cs2_disconnect():
    d = cs2_cfg_dir()
    if d:
        try:
            (d / CS2_CFG).unlink(missing_ok=True)
        except OSError as e:
            return f"Kunde inte ta bort filen: {e}"
    return ""


def cs2_running(max_age=0.0):
    if os.environ.get("GOBLINCAKES_RECORDER_CS2"):  # tests: pretend CS2 runs
        return True
    return "cs2" in processes(max_age)


# The maps' real names where the file name is short (5 Dec, the user: "Rätt namn på kartor" – de_cbble showed as "Cbble")
CS2_MAP_NAMES = {"cbble": "Cobblestone", "dust2": "Dust II", "shortdust": "Shortdust", "shortnuke": "Shortnuke"}


def cs2_map_name(raw):
    """de_mirage → Mirage, cs_office → Office, de_cbble → Cobblestone, workshop/123/aim_map → aim_map."""
    name = raw.rsplit("/", 1)[-1]
    if re.match(r"^(de|cs|ar|dz|gd)_", name):
        key = name.split("_", 1)[1]
        name = CS2_MAP_NAMES.get(key.lower()) or key.replace("_", " ").title()
    return name


def cs2_shown_name(name):
    """A name saved before 5 Dec as it is shown now ("Cbble" → Cobblestone) – the saved files are left as they are."""
    return CS2_MAP_NAMES.get(str(name or "").lower().replace(" ", ""), name)


def cs2_mode_on(cfg, mode):
    """Is this mode chosen under Counter-Strike 2? Modes not in CS2_MODES count as "other"."""
    modes = cfg.get("cs2Modes", DEFAULTS["cs2Modes"])
    return (mode if mode in CS2_MODES else "other") in modes


def cs2_has_rounds(mode):
    """Deathmatch (and Arms Race) have no rounds: round_kills just grows, and there is no score."""
    return mode not in ("deathmatch", "gungameprogressive")


def cs2_kill_text(n, headshot):
    return ({1: "Kill", 5: "ACE"}.get(n) or f"{n}K") + (" · HS" if headshot else "")


# The match → clips (22 Oct, the user's wish – a whole match is 7–10 GB on Bäst): every 2K–ACE
# as its own clip, a reel with all your kills, then the whole match goes. Cut without
# re-encoding (keyframes every 2 s – a clip may start up to 2 s earlier), all audio tracks.
CLIP_BEFORE, CLIP_AFTER = 5.0, 3.0  # 2K–ACE: before the first kill of the round, after the last …
# … and between them the reel's pieces (2 Nov, the user: a 3K ran the whole round from the first kill to the last,
# the reel cut far better) – kills more than REEL_JOIN apart skip the walk between
REEL_BEFORE, REEL_AFTER = 3.0, 1.5  # each kill in the reel …
REEL_JOIN = 8.0  # … and kills at most this far apart become one piece (22 Oct, the user: it jumped
# from a kill straight to a death without what happened between)


def kill_pieces(kills, spawns, dur, first_before=REEL_BEFORE, last_after=REEL_AFTER):
    """Kill times → [(start, end, [kill times])]: a short piece round each kill, kills at most REEL_JOIN apart in
    one piece, never from the death screen. first_before/last_after: more before the first and after the last."""
    pieces = []
    for i, t in enumerate(kills):
        s = max(t - (first_before if i == 0 else REEL_BEFORE), 0)
        e = min(t + (last_after if i == len(kills) - 1 else REEL_AFTER), dur)
        s = max([s] + [sp for sp in spawns if sp < t])  # just spawned: not from the death screen
        if pieces and t - pieces[-1][2][-1] <= REEL_JOIN:
            pieces[-1] = (pieces[-1][0], e, pieces[-1][2] + [t])
        else:
            pieces.append((s, e, [t]))
    return pieces


def cs2_clip_plan(meta):
    """[(label, round, [(start, end, [kill times])])] for the multikills, and the reel's pieces
    [(start, end, [kill times])]."""
    dur = meta.get("duration") or 0
    rounds = cs2_has_rounds(meta.get("mode"))
    rnd, per_round = 1, {}
    kills = []
    for m in sorted(meta.get("markers", []), key=lambda m: m["t"]):
        if m["kind"] == "round":
            rnd += 1
        elif m["kind"] == "kill":
            kills.append(m["t"])
            per_round.setdefault(rnd, []).append(m["t"])
    spawns = meta.get("spawns")
    if spawns is None:  # videos from before 22 Oct: about when you were back after a death
        spawns = [m["t"] + 1.0 for m in meta.get("markers", []) if m["kind"] == "death"]
    multi = []
    if rounds:
        for r, ts in sorted(per_round.items()):
            if len(ts) >= 2:
                label = "ACE" if len(ts) >= 5 else f"{len(ts)}K"
                multi.append((label, r, kill_pieces(ts, spawns, dur, CLIP_BEFORE, CLIP_AFTER)))
    return multi, kill_pieces(kills, spawns, dur)


def video_length(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
                        str(path)], capture_output=True, text=True)
    try:
        return float(r.stdout.strip())
    except ValueError:
        return 0.0


def cut_copy(video, start, end, dest):
    """All streams (the three audio tracks too), no re-encoding. True if the file is there.
    A .ts piece (for the reel): MPEG-TS joins without the time stamp jumps MP4 pieces gave."""
    out = ["-f", "mpegts"] if dest.suffix == ".ts" else ["-avoid_negative_ts", "make_zero", "-movflags", "+faststart"]
    r = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-ss", f"{start:.3f}",
                        "-i", str(video), "-t", f"{end - start:.3f}", "-map", "0", "-c", "copy", *out, str(dest)],
                       capture_output=True, text=True)
    return r.returncode == 0 and video_length(dest) > 0.5


def cs2_make_clips(meta_path, keep_match=False):
    """Makes the clips of a CS2 match (each with its own .json, "parent" = the match) and, when
    they are all there, removes the match's video (its .json and picture stay, for the card).
    Returns (the clips' names, error text)."""
    meta_path = Path(meta_path)
    meta = json.loads(meta_path.read_text())
    folder, video = meta_path.parent, meta_path.parent / meta["file"]
    if not video.is_file():
        return [], "Matchens film finns inte."
    multi, pieces = cs2_clip_plan(meta)
    base = Path(meta["file"]).stem
    made, todo = [], []
    shared = {k: meta.get(k) for k in ("name", "difficulty", "result", "score", "tracks", "codec", "fps",
                                       "player", "map", "mode")}

    def clip_meta(dest, label, rnd, start, length, marks):
        data = dict(shared, file=dest.name, kind="cs2clip", parent=meta["file"], clip=label, round=rnd,
                    started=meta["started"] + start, fight=length, duration=length, fightStart=0,
                    markers=marks)
        dest.with_suffix(".json").write_text(json.dumps(data, ensure_ascii=False, indent=1))
        make_thumb(dest, min(max((marks[0]["t"] if marks else 1) - 0.5, 0), max(length - 0.5, 0)),
                   dest.with_suffix(".jpg"))
        made.append(dest.name)

    texts = {m["t"]: m["text"] for m in meta["markers"] if m["kind"] == "kill"}

    def cut_pieces(pieces, dest):
        """The pieces one after another into dest (MPEG-TS pieces joined, no re-encoding) → (length, kill marks),
        or None. One piece is cut straight."""
        if len(pieces) == 1:
            s, e, ts = pieces[0]
            if not cut_copy(video, s, e, dest):
                return None
            length = video_length(dest)
            lead = length - (e - s)  # the cut starts on the keyframe before
            return length, [{"t": round(t - s + lead, 2), "kind": "kill", "text": texts.get(t, "Kill")} for t in ts]
        tmp = folder / f".goblincakes-reel-{os.getpid()}"
        tmp.mkdir(exist_ok=True)
        try:
            parts, marks, at = [], [], 0.0
            for i, (s, e, ts) in enumerate(pieces):
                part = tmp / f"{i:04d}.ts"
                if not cut_copy(video, s, e, part):
                    continue
                length = video_length(part)
                lead = length - (e - s)
                marks += [{"t": round(at + t - s + lead, 2), "kind": "kill", "text": texts.get(t, "Kill")} for t in ts]
                parts.append(part)
                at += length
            (tmp / "list.txt").write_text("".join(f"file '{p.name}'\n" for p in parts))
            r = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0",
                                "-i", str(tmp / "list.txt"), "-map", "0", "-c", "copy", "-movflags", "+faststart",
                                str(dest)], capture_output=True, text=True)
            if parts and r.returncode == 0 and video_length(dest) > 0.5:
                return video_length(dest), marks
            return None
        finally:
            shutil.rmtree(tmp, ignore_errors=True)

    for label, rnd, parts in multi:
        dest = folder / (safe_name(f"{base} – {label} runda {rnd}") + video.suffix)
        todo.append(dest)
        done = cut_pieces(parts, dest)
        if done:
            clip_meta(dest, label, rnd, parts[0][0], *done)
    if pieces:
        dest = folder / (safe_name(f"{base} – alla kills") + video.suffix)
        todo.append(dest)
        done = cut_pieces(pieces, dest)
        if done:
            clip_meta(dest, "Alla kills", None, pieces[0][0], *done)
    if len(made) < len(todo):
        return made, f"{len(todo) - len(made)} av {len(todo)} klipp gick inte att göra – hela matchen sparas."
    data = json.loads(meta_path.read_text())
    data["clipsMade"] = True
    if made and not keep_match and not data.get("keep") and data.get("demo") != "waiting":
        video.unlink(missing_ok=True)
        data["videoRemoved"] = True
    meta_path.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    return made, ""


# ---------------------------------------------------------------- CS2 step 2: the demo
# (22 Oct, the user's decision) A Competitive/Premier/Wingman match keeps its whole video until
# its demo is read: CS2's own download (Watch → Your Matches → game/csgo/replays/) or your own
# `record` (game/csgo/) is found by the service, or picked by hand (FACEIT …). The demo knows
# what GSI can't: who was alive (clutches), entry kills, trades, damage, accuracy, utility and
# money. Only your own numbers – the other nine are Leetify's job. No demo in 3 days: the video
# goes, the clips and the card stay. The demo files are left where they are.
DEMO_LIB = Path(os.environ.get("GOBLINCAKES_DEMOPARSER", "/usr/lib/goblincakes/demoparser"))  # the image's build
DEMO_MODES = ("competitive", "scrimcomp2v2", "premier")  # Valve keeps demos of these
DEMO_WAIT = 3 * 24 * 3600
DEMO_SEEN = CACHE_DIR / "cs2-demos.json"  # demos already looked at (path → mtime)
TICKRATE = 64
TRADE_TIME = 5.0  # killing the enemy who killed your teammate this soon after = a trade
CLUTCH_BEFORE, CLUTCH_AFTER = 3.0, 3.0
ALIGN_SLACK = 1.5  # GSI's times and the demo's ticks may differ this much and still pair
NOT_GUNS = re.compile(r"knife|bayonet|grenade|flashbang|smoke|molotov|decoy|inferno|c4|taser|world")
# player_hurt names only the base gun (an M4A1-S hit = "m4a1") – fires and kills name the real one
SAME_GUN = {"m4a1_silencer": "m4a1", "m4a1_silencer_off": "m4a1", "usp_silencer": "hkp2000",
            "usp_silencer_off": "hkp2000", "revolver": "deagle", "cz75a": "p250"}
GRENADES = {"flashbang": "flash", "smokegrenade": "smoke", "hegrenade": "he", "molotov": "molotov",
            "incgrenade": "molotov", "decoy": "decoy"}
WEAPON_NAMES = {"ak47": "AK-47", "m4a1": "M4A4", "m4a1_silencer": "M4A1-S", "awp": "AWP", "deagle": "Desert Eagle",
                "usp_silencer": "USP-S", "hkp2000": "P2000", "glock": "Glock-18", "p250": "P250",
                "fiveseven": "Five-SeveN", "tec9": "Tec-9", "cz75a": "CZ75-Auto", "elite": "Dual Berettas",
                "revolver": "R8", "ssg08": "SSG 08", "famas": "FAMAS", "galilar": "Galil AR", "aug": "AUG",
                "sg556": "SG 553", "mac10": "MAC-10", "mp9": "MP9", "mp7": "MP7", "mp5sd": "MP5-SD",
                "ump45": "UMP-45", "p90": "P90", "bizon": "PP-Bizon", "nova": "Nova", "xm1014": "XM1014",
                "mag7": "MAG-7", "sawedoff": "Sawed-Off", "negev": "Negev", "m249": "M249",
                "g3sg1": "G3SG1", "scar20": "SCAR-20", "taser": "Zeus", "hegrenade": "HE-granat",
                "inferno": "molotov", "knife": "kniv"}


def weapon_name(raw):
    w = str(raw or "").removeprefix("weapon_")
    if w.startswith(("knife", "bayonet")):
        return "kniv"
    return WEAPON_NAMES.get(w, w.upper() if w else "?")


def cs2_demo_dirs():
    """Where CS2 puts demos: replays/ (Watch → Your Matches) and csgo/ (your own `record`)."""
    d = cs2_cfg_dir()
    return [d.parent / "replays", d.parent] if d else []


def cs2_demo_files():
    out = []
    for d in cs2_demo_dirs():
        out += [p for p in d.glob("*.dem") if p.is_file()]
    return sorted(out, key=lambda p: p.stat().st_mtime)


def cs2_waiting(folder):
    """The matches whose video waits for a demo, oldest first."""
    return sorted((v for v in video_files(folder) if v.get("kind") == "cs2" and v.get("demo") == "waiting"),
                  key=lambda v: v.get("started", 0))


def demoparser_ok():
    return (DEMO_LIB / "demoparser2").is_dir()


def _sid(v):
    """A steamid from the demo as text ("" for none – pandas gives NaN)."""
    return "" if v is None or v != v or v == "" else str(v).split(".")[0]


def _float(value):
    """A number from a demo row: missing and NaN (pandas' empty cell) = 0."""
    try:
        value = float(value or 0)
    except (TypeError, ValueError):
        return 0.0
    return 0.0 if math.isnan(value) else value


def _flag(value):
    """A yes/no from a demo row: NaN (pandas' empty cell) is no, not yes."""
    return bool(value) and value == value


def _int(value):
    return int(_float(value))


def _team(value):
    """A team as CS2's number (2 = T, 3 = CT): demoparser2 now says "CT"/"T" for round_end's winner – every demo
    crashed on int("CT") (DatHost test demo, 31 Oct)."""
    text = str(value or "").strip().upper()
    if text in ("CT", "COUNTER-TERRORIST", "COUNTERTERRORIST"):
        return 3
    if text in ("T", "TERRORIST", "TERRORISTS"):
        return 2
    try:
        return int(float(text or 0))
    except ValueError:
        return 0


def cs2_view_lag(shots):
    """{steamid: ticks} – how far back in time each player saw the others when shooting (ping + interpolation, 4–7
    ticks), from the demo's bullet_damage: the server rewinds the enemy to render_tick (checked 29 Dec against
    player_bullet_hit's victim_pos). Only for the cheat check: TTD and sikte are compared with Leetify as they are."""
    lags = {}
    for r in shots:
        lag = _float(r.get("attack_tick_count")) + _float(r.get("attack_tick_frac")) \
            - _float(r.get("render_tick_count")) - _float(r.get("render_tick_frac"))
        if 0 < lag < 30:
            lags.setdefault(_sid(r.get("attacker_steamid")), []).append(lag + SHOT_DELAY)
    return {sid: statistics.median(xs) for sid, xs in lags.items() if len(xs) >= 3}


def cs2_demo_load(path):
    """What we use of a demo, as plain lists (no pandas outside this function)."""
    if str(DEMO_LIB) not in sys.path:
        sys.path.insert(0, str(DEMO_LIB))
    from demoparser2 import DemoParser  # noqa: PLC0415 – ~490 MB of libraries, only when a demo is read

    p = DemoParser(str(path))

    def rows(event, **kw):
        try:
            df = p.parse_event(event, **kw)
        except Exception:  # noqa: BLE001 – an event the demo doesn't have
            return []
        return df.to_dict("records") if df is not None and len(df) else []

    live = [r["tick"] for r in rows("round_announce_match_start")] or [r["tick"] for r in rows("begin_new_match")]
    start = max(live) if live else 0
    other = {"other": ["is_warmup_period"]}

    def live_rows(event, **kw):
        return sorted((r for r in rows(event, **kw, **other) if r["tick"] >= start and not r.get("is_warmup_period")),
                      key=lambda r: r["tick"])

    round_ends = [{"tick": r["tick"], "winner": _team(r.get("winner"))} for r in live_rows("round_end")]
    freeze = [r["tick"] for r in live_rows("round_freeze_end")]
    names = {}  # from the ticks: a demo you record yourself has no player list (DatHost test demo, 31 Oct)
    at = {}  # freeze-end tick → {steamid: [team, alive, equipment value]}
    if freeze:
        try:
            df = p.parse_ticks(["team_num", "is_alive", "current_equip_value", "name"], ticks=freeze)
            for r in df.to_dict("records"):
                if _sid(r["steamid"]) not in ("", "0") and isinstance(r.get("name"), str):
                    names[_sid(r["steamid"])] = r["name"]
                at.setdefault(r["tick"], {})[_sid(r["steamid"])] = [_int(r["team_num"] or 0), bool(_int(r["is_alive"])),
                                                                    _int(r["current_equip_value"] or 0)]
        except Exception:  # noqa: BLE001
            pass
    players = {}
    try:
        for r in p.parse_player_info().to_dict("records"):
            players[_sid(r["steamid"])] = str(r["name"])
    except Exception:  # noqa: BLE001
        pass
    players = players or names
    header = p.parse_header()
    return {
        "map": header.get("map_name", ""), "server": str(header.get("server_name") or ""),
        "lag": cs2_view_lag(rows("bullet_damage")),
        "addons": str(header.get("addons") or ""), "players": players, "start": start,
        "roundEnds": round_ends, "freeze": [{"tick": t, "players": at.get(t, {})} for t in freeze],
        "deaths": [{"tick": r["tick"], "victim": _sid(r.get("user_steamid")), "killer": _sid(r.get("attacker_steamid")),
                    "assister": _sid(r.get("assister_steamid")), "flash": _flag(r.get("assistedflash")),
                    "weapon": str(r.get("weapon") or ""), "hs": _flag(r.get("headshot")),
                    "wall": _int(r.get("penetrated") or 0) > 0, "smoke": _flag(r.get("thrusmoke")),
                    "noscope": _flag(r.get("noscope")), "blind": _flag(r.get("attackerblind"))}
                   for r in live_rows("player_death")],
        "hurts": [{"tick": r["tick"], "victim": _sid(r.get("user_steamid")), "attacker": _sid(r.get("attacker_steamid")),
                   "dmg": _int(r.get("dmg_health") or 0), "health": _int(r.get("health") or 0),
                   "weapon": str(r.get("weapon") or "")} for r in live_rows("player_hurt")],
        # n = the bullet's place in the spray (0 = the first), speed = how fast you moved (units/s),
        # duck = how crouched (0–1; counter-strafe leaves crouched shots out)
        "fires": [{"tick": r["tick"], "who": _sid(r.get("user_steamid")), "weapon": str(r.get("weapon") or ""),
                   "n": _int(r.get("user_shots_fired") or 0),
                   "speed": math.hypot(_float(r.get("user_velocity_X")), _float(r.get("user_velocity_Y"))),
                   "duck": _float(r.get("user_duck_amount"))}
                  for r in live_rows("weapon_fire", player=["shots_fired", "velocity_X", "velocity_Y", "duck_amount"])],
        "blinds": [{"tick": r["tick"], "victim": _sid(r.get("user_steamid")), "attacker": _sid(r.get("attacker_steamid")),
                    "time": _float(r.get("blind_duration") or 0)} for r in live_rows("player_blind")],
    }


def cs2_demo_me(raw, steamid="", name=""):
    """Your steamid in the demo – by the id GSI gave, or by the name (videos from before step 2)."""
    if steamid and steamid in raw["players"]:
        return steamid
    for sid, n in raw["players"].items():
        if name and n.strip().lower() == name.strip().lower():
            return sid
    return ""


def cs2_demo_analyse(raw, me):
    """Your match from the demo: kills (weapon, wallbang, smoke, entry, trade), clutches, the
    numbers (K/D, ADR, KAST, HS %, accuracy per weapon, utility, money) and each round."""
    ends = raw["roundEnds"]
    n = len(ends)

    def round_of(tick):  # the round a tick belongs to (None after the last round's end)
        for i, e in enumerate(ends):
            if tick <= e["tick"]:
                return i
        return None

    teams = [{} for _ in range(n)]  # per round: steamid → team
    alive0 = [set() for _ in range(n)]
    equip = [None] * n  # your equipment's value when the round starts (none: ended before, a surrender)
    last = {}
    for f in raw["freeze"]:
        r = round_of(f["tick"])
        if r is not None:
            teams[r] = {sid: v[0] for sid, v in f["players"].items() if v[0] in (2, 3)}
            alive0[r] = {sid for sid, v in f["players"].items() if v[0] in (2, 3) and v[1]}
            if me in f["players"]:
                equip[r] = f["players"][me][2]
    for r in range(n):  # a round without its freeze end: the round before's teams
        if not teams[r] and last:
            teams[r], alive0[r] = dict(last["t"]), set(last["a"])
        if teams[r]:
            last = {"t": teams[r], "a": alive0[r]}
    my_team = [teams[r].get(me, 0) for r in range(n)]

    # A demo you record yourself (record on DatHost, 31 Oct): the other team's players are never named in the
    # events – a kill of yours has no victim. Then a nameless player is the other team.
    pov = sum(1 for d in raw["deaths"] if not d["killer"] or not d["victim"]) > len(raw["deaths"]) / 2

    def enemy(r, sid):
        if not sid:
            return pov
        return teams[r].get(sid) not in (None, my_team[r])

    def mate(r, sid):
        return bool(sid) and sid != me and teams[r].get(sid) == my_team[r]

    kills, deaths, assists, flash_assists = [], [], 0, 0
    clutches = []
    rounds = [{"r": r + 1, "won": ends[r]["winner"] == my_team[r] and my_team[r] > 0, "k": 0, "dmg": 0,
               "died": False, "kast": False, "equip": equip[r], "clutch": 0} for r in range(n)]
    entry = {"won": 0, "lost": 0}
    trades = traded = 0
    by_round = {}
    for d in raw["deaths"]:
        r = round_of(d["tick"])
        if r is not None and my_team[r]:
            by_round.setdefault(r, []).append(d)
    for r, ds in by_round.items():
        alive = set(alive0[r])
        first = True
        clutch = None
        mate_deaths = []  # (tick, killer)
        for d in ds:
            alive.discard(d["victim"])
            if d["killer"] == me and enemy(r, d["victim"]):
                k = dict(d, round=r + 1, entry=first, trade=any(d["tick"] - t <= TRADE_TIME * TICKRATE and kr == d["victim"]
                                                                 for t, kr in mate_deaths))
                kills.append(k)
                rounds[r]["k"] += 1
                trades += k["trade"]
                if first:
                    entry["won"] += 1
            elif d["victim"] == me:
                rounds[r]["died"] = True
                deaths.append(dict(d, round=r + 1))
                if first and enemy(r, d["killer"]):
                    entry["lost"] += 1
                # traded: a teammate killed your killer soon after
                if any(o["killer"] != me and mate(r, o["killer"]) and o["victim"] == d["killer"]
                       and 0 <= o["tick"] - d["tick"] <= TRADE_TIME * TICKRATE for o in ds):
                    rounds[r]["kast"] = True
                    traded += 1
            elif mate(r, d["victim"]):
                mate_deaths.append((d["tick"], d["killer"]))
            if d["assister"] == me and enemy(r, d["victim"]):
                assists += 1
                flash_assists += d["flash"]
                rounds[r]["kast"] = True
            if enemy(r, d["killer"]) or enemy(r, d["victim"]):
                first = False
            mine = {s for s in alive if teams[r].get(s) == my_team[r]}
            theirs = {s for s in alive if enemy(r, s)}
            if clutch is None and mine == {me} and theirs:
                clutch = {"round": r + 1, "vs": len(theirs), "start": d["tick"], "end": ends[r]["tick"],
                          "won": rounds[r]["won"]}
        if clutch:
            clutch["kills"] = sum(1 for k in kills if k["round"] == r + 1 and k["tick"] >= clutch["start"])
            clutches.append(clutch)
            rounds[r]["clutch"] = clutch["vs"] if clutch["won"] else -clutch["vs"]
    for rd in rounds:
        rd["kast"] = rd["kast"] or rd["k"] > 0 or not rd["died"]

    # damage (capped at the health the enemy had left), hits and shots per weapon
    health, dmg, util = {}, 0, {"heDmg": 0, "fireDmg": 0}
    weapons, variant = {}, {}  # base gun → numbers; base gun → {the name you shot with: shots}
    hit_shots = set()  # (gun, tick): a shotgun's pellets (or a bullet through two players) = one hit

    def gun(w, count=0):
        base = SAME_GUN.get(w, w)
        v = variant.setdefault(base, {})
        v[w] = v.get(w, 0) + count
        return weapons.setdefault(base, {"shots": 0, "hits": 0, "kills": 0, "hs": 0})
    for h in raw["hurts"]:
        r = round_of(h["tick"])
        if r is None:
            continue
        left = health.get((r, h["victim"]), 100) if h["victim"] else h["dmg"] + h["health"]
        health[(r, h["victim"])] = h["health"]  # everyone's hits (29 Dec: only yours gave 4 ADR too much – a mate's damage twice)
        if h["attacker"] != me or not enemy(r, h["victim"]):
            continue
        real = min(h["dmg"], left, 100)
        dmg += real
        rounds[r]["dmg"] += real
        w = h["weapon"].removeprefix("weapon_")
        if w == "hegrenade":
            util["heDmg"] += real
        elif w in ("inferno", "molotov", "incgrenade"):
            util["fireDmg"] += real
        elif w and not NOT_GUNS.search(w):
            base = SAME_GUN.get(w, w)
            if (base, h["tick"]) not in hit_shots and (base, h["tick"] - 1) not in hit_shots:
                hit_shots.add((base, h["tick"]))
                gun(w)["hits"] += 1
    thrown = {"flash": 0, "smoke": 0, "he": 0, "molotov": 0, "decoy": 0}
    for f in raw["fires"]:
        if f["who"] != me or round_of(f["tick"]) is None:
            continue
        w = f["weapon"].removeprefix("weapon_")
        if w in GRENADES:
            thrown[GRENADES[w]] += 1
        elif w and not NOT_GUNS.search(w):
            gun(w, 1)["shots"] += 1
    for k in kills:
        w = k["weapon"].removeprefix("weapon_")
        if w and not NOT_GUNS.search(w):
            g = gun(w, 1)
            g["kills"] += 1
            g["hs"] += k["hs"]
    flashed = sum(1 for b in raw["blinds"] if b["attacker"] == me and b["time"] >= 1.0
                  and (r := round_of(b["tick"])) is not None and enemy(r, b["victim"]))
    team_flashed = sum(1 for b in raw["blinds"] if b["attacker"] == me and b["time"] >= 1.0
                       and (r := round_of(b["tick"])) is not None and mate(r, b["victim"]))

    nk, nd = len(kills), len(deaths)
    played = max(n, 1)
    buys = {"eco": [], "force": [], "full": []}
    bought = [rd for rd in rounds if rd["equip"] is not None]
    for rd in bought:
        buys["eco" if rd["equip"] < 1500 else "force" if rd["equip"] < 4000 else "full"].append(rd)
    stats = {
        "kills": nk, "deaths": nd, "assists": assists, "kd": round(nk / max(nd, 1), 2),
        "adr": round(dmg / played, 1), "kast": round(100 * sum(rd["kast"] for rd in rounds) / played),
        "hs": round(100 * sum(k["hs"] for k in kills) / max(nk, 1)),
        "entryWon": entry["won"], "entryLost": entry["lost"], "trades": trades, "traded": traded,
        "clutchWon": sum(c["won"] for c in clutches), "clutches": len(clutches),
        "clutchVs": {str(n): [sum(c["won"] for c in clutches if c["vs"] == n), sum(c["vs"] == n for c in clutches)]
                     for n in range(1, 6)},
        "multi": {f"{c}K" if c < 5 else "ACE": sum(1 for rd in rounds if (rd["k"] == c if c < 5 else rd["k"] >= 5))
                  for c in (2, 3, 4, 5)},
        "wallbangs": sum(k["wall"] for k in kills), "smokeKills": sum(k["smoke"] for k in kills),
        "noscopes": sum(k["noscope"] for k in kills), "blindKills": sum(k["blind"] for k in kills),
        "thrown": thrown, "flashed": flashed, "teamFlashed": team_flashed, "flashAssists": flash_assists, **util,
        "weapons": sorted(({"name": weapon_name(max(variant[w], key=variant[w].get)), **v, "acc": round(100 * v["hits"] / v["shots"]) if v["shots"] else None}
                           for w, v in weapons.items() if v["kills"] or v["shots"] >= 5),
                          key=lambda v: (-v["kills"], -v["shots"])),
        "buys": {b: {"rounds": len(rs), "won": sum(rd["won"] for rd in rs), "kills": sum(rd["k"] for rd in rs)}
                 for b, rs in buys.items()},
        "avgEquip": round(sum(rd["equip"] for rd in bought) / max(len(bought), 1)),
    }
    won = sum(rd["won"] for rd in rounds)
    return {"map": raw["map"], "rounds": n, "score": [won, n - won], "kills": kills, "deaths": deaths,
            "clutches": clutches, "stats": stats, "perRound": rounds, "roundEnds": [e["tick"] for e in ends]}


# Time to damage and crosshair placement (22 Oct, the user's wish). Approximate: awpy's map
# geometry (downloaded once per map release to ~/.cache/goblincakes/awpy) says whether you
# could see the enemy through the walls; smokes come from the demo, flashes are not counted.
# An encounter = an enemy you can see (free line of sight, inside the screen, no smoke between)
# after he was out of sight. What counts as seen, time to damage and placement: see HIT_WINDOW.
AWPY_DIR = CACHE_DIR / "awpy"
AWPY_REFRESH = 7 * 24 * 3600  # look for newer map geometry (CS2 updates the maps) this often
AIM_FOV = 53.0  # half of CS2's ~106° wide view (16:9) – an enemy farther out is not on the screen
AIM_GAP = TICKRATE  # out of sight this long and back = a new encounter
TTD_WINDOW = 2 * TICKRATE
# TTD, sikte and spray as Leetify's glossary says (29 Dec, the user: "skiljer väldigt mycket"; fitted on 11 matches, all ten
# players, against Leetify's own numbers): an enemy is seen when any part of him is; TTD = seen → your first hit, the median;
# sikte = how far the crosshair turned from seen to that hit, the mean; spray = below. Off by 47 ms, 1.2° and 5.7 points
# on average (before: 88 ms, 2.7°, 11.4). REAKT., 1:A and the cheat check keep their own ways of looking.
HIT_WINDOW = 112        # ticks from seen to the hit
TTD_GAP, CP_GAP = 32, 8  # ticks out of sight before it counts as seeing him anew
SIGHT_PARTS = ((13, 14), (-13, 14), (0, 30), (0, 56))  # shoulders, hips, feet: units to the side, below the head
SPRAY_SLACK = 6         # ticks since an enemy was in sight for a spray's shot to count …
SPRAY_FROM = 2          # … from the third bullet on
SMOKE_RADIUS = 144.0
EYE, DUCK = 64.0, 18.0  # eye height standing, and how much lower crouched
# Shots (22 Oct, the user's wish): only shots in a fight count – an enemy on your screen with free
# sight up to FIGHT_SLACK before (without the map's geometry: one of your hits within a second)
FIGHT_SLACK = TICKRATE // 2
NO_SHOT_STATS = re.compile(NOT_GUNS.pattern + r"|nova|xm1014|mag7|sawedoff")  # shotguns: many pellets
# Spray and counter-strafe as Leetify's glossary defines them (15 Nov, the user's decision – compared on two
# Premier matches, all ten players: counter-strafe off by 3.6 points on average, was 23 with only the
# first bullet of every gun): rifles only; a spray = 3+ shots in a row (which of them count: SPRAY_FROM);
# counter-strafe = every rifle shot not crouched, good below 34 % of the top speed
RIFLES = {"ak47", "m4a1", "m4a1_silencer", "m4a1_silencer_off", "famas", "galilar", "aug", "sg556"}
SPRAY_MIN = 3
CROUCHED = 0.5
# A gun is accurate below 34 % of its top speed (units/s; others 240)
MAX_SPEED = {"ak47": 215, "m4a1": 225, "m4a1_silencer": 225, "famas": 220, "galilar": 215, "aug": 220,
             "sg556": 210, "awp": 200, "ssg08": 230, "g3sg1": 215, "scar20": 215, "mp7": 220, "mp5sd": 235,
             "ump45": 230, "p90": 230, "negev": 150, "m249": 195, "deagle": 230, "revolver": 180}
STILL = 0.34


# The cheat check (22 Nov, the user's wish – "we were fairly sure we met cheaters"): signs in the demo, for
# everyone in the match, never a verdict. Tuned on the user's own demos (docs/anteckningar.md "CS2 fuskkollen").
WALL_DEG = 4.0          # the crosshair this close to a hidden enemy's head …
WALL_MIN_DIST = 200.0   # … not someone right behind a thin corner
WALL_GAP = 4            # ticks the crosshair may slip off and still be the same following
TRACK_TICKS = TICKRATE // 4  # … for a quarter of a second at least …
TRACK_MOVE = 6.0        # … while he moved this many degrees across your screen (you had to follow him)
CLEAN_BEFORE = TICKRATE // 2
FAST_REACT_MS = 200     # people need ~200 ms or more from seeing to shooting (150 until 29 Dec, with the lag left out)
SNAP_BEFORE = 8         # ticks before a kill to look for a snap
SNAP_DEG = 15.0         # degrees in one tick (960°/s) – on the user's demos no one went over 10 just before a hit
# Triggerbot (22 Nov, the user suspected one): a first shot while the crosshair is on an enemy who walked into it (it moved
# < TRIGGER_STILL_DEG the TRIGGER_STILL_TICKS before) – fired within TRIGGER_QUICK_TICKS (31 ms) of him arriving = quick.
# A human needs ~150 ms; one who hears steps may pre-fire, so it takes many such shots (SUSPECT_TRIGGER_MIN).
ON_MIN_DEG = 0.8
HEAD_R, BODY_R = 5.0, 13.0          # units: what counts as "on him"
CHEST_DOWN = 24.0                   # … the chest, below the head
TRIGGER_STILL_TICKS = 8
TRIGGER_STILL_DEG = 2.0
TRIGGER_QUICK_TICKS = 2
# 29 Dec (the user's Mirage match 20 Dec: an enemy turned 18° onto them and fired one tick after arriving – no sign saw it):
# the check now looks at the enemy where the shooter saw him (cs2_view_lag), a kill with the first bullet counts
# (the victim is dead on that very tick), and shots after a turn are measured too: did it go off as the crosshair arrived?
VIEW_LAG = 5.5          # ticks, when the demo doesn't say (too few hits)
SHOT_DELAY = 1.1        # the demo's tick for a shot comes this much after the shooter's own
DEAD_SLACK = 3          # ticks after his death an enemy still counts
HEAD_FWD = 9.0          # the head leans forward of the player's middle (fitted on the demo's own head hits)
TRAIL = 32              # ticks of everyone's positions kept
TURN_TICKS = 15
TURN_DEG = 3.0          # the crosshair turned at least this much towards him just before the shot
ARRIVE_TICKS = 2        # fired on the tick it reached him or the next (16 ms)
BODY_LINE, BODY_W = (0, 8, 16, 24, 32, 40), 8.0  # units below the head's middle; half the body's width
DUEL_DEG, DUEL_BRAKE = 6.0, 0.6  # a duel to look at: a bigger turn, still ≥ 60 % of its top speed on arrival, and a hit


def _deg(u, v):
    return math.degrees(math.acos(max(-1.0, min(1.0, u[0] * v[0] + u[1] * v[1] + u[2] * v[2]))))


def cs2_awpy_prune():
    """Keeps the newest release, and for each map the newest release that has it as its backup (22 Nov, the user:
    "spara äldre versionen som backup … byt ut dom när det kommer ny version"); the rest goes (~100–140 MB each)."""
    versions = sorted((d for d in AWPY_DIR.iterdir() if d.is_dir() and d.name.isdigit()), key=lambda d: int(d.name)) \
        if AWPY_DIR.is_dir() else []
    keep, seen = set(versions[-1:]), set()
    for d in reversed(versions):
        maps = {m.stem for m in (d / "geometry").glob("*.mesh")}
        if maps - seen:
            keep.add(d)
        seen |= maps
    for d in versions:
        if d not in keep:
            shutil.rmtree(d, ignore_errors=True)
    return sorted(d.name for d in keep)


def cs2_map_mesh(map_name):
    """awpy's collision geometry for the map (a download the first time), or None."""
    os.environ["AWPY_DATA_DIR"] = str(AWPY_DIR)
    from awpy import data  # noqa: PLC0415
    try:
        local = data.local_versions()
        old = not local or time.time() - (AWPY_DIR / local[-1]).stat().st_mtime > AWPY_REFRESH
        if old:  # a newer release of the maps? (no network: the cached one)
            socket.setdefaulttimeout(20)
            try:
                return data.mesh_path(map_name, version=int(data.latest_version()))
            except (OSError, ValueError):
                pass
            finally:
                cs2_awpy_prune()
        return data.mesh_path(map_name)
    except (OSError, ValueError, FileNotFoundError):
        pass
    # Not in the newest release: the newest one we have that has it (22 Nov – awpy-data's releases from 19 Nov
    # have no de_inferno; Inferno hasn't changed in years, the user: "den har inte ändrats på många år")
    for version in reversed(data.local_versions()):
        mesh = AWPY_DIR / version / "geometry" / f"{map_name}.mesh"
        if mesh.is_file():
            return mesh
    return None



# Workshop maps (de_cbble on DatHost, 31 Oct): awpy only has Valve's maps, so the walls come out of the map's own .vpk
# with Source 2 Viewer (ValveResourceFormat's CLI – it only reads the game's files), fetched the first time it's needed
S2V_VERSION = "20.1"
S2V_URL = f"https://github.com/ValveResourceFormat/ValveResourceFormat/releases/download/{S2V_VERSION}/cli-linux-x64.zip"
S2V_DIR = CACHE_DIR / "source2viewer"
S2V_FILES = ("Source2Viewer-CLI", "libSkiaSharp.so", "libspirv-cross.so")
WORKSHOP_MESH_DIR = AWPY_DIR / "workshop"
WORKSHOP_RETRY = 24 * 3600  # a map that couldn't be made: tried again after this long
# Collision that doesn't hide anyone: player/NPC clips, ladders, fences bullets pass, windows – and glass
NOT_WALLS = {"playerclip", "npcclip", "ladder", "passbullets", "window"}
SEE_THROUGH = {"glass"}


def cs2_workshop_vpk(addon="", map_name=""):
    """The workshop map's .vpk: by its id (the demo's addons, GSI's workshop/<id>/<map>) or by the map's name in it."""
    found = re.match(r"workshop/(\d+)/", map_name or "")
    ids = re.findall(r"\d+", addon or "") + ([found.group(1)] if found else [])
    name = (map_name or "").rsplit("/", 1)[-1]
    folders = [lib / "steamapps/workshop/content/730" for lib in steam_libraries()]
    for folder in folders:
        for i in ids:
            for vpk in sorted((folder / i).glob("*.vpk")):
                return vpk
    if name:
        for folder in folders:
            for vpk in folder.glob("*/*.vpk"):
                try:
                    with vpk.open("rb") as f:
                        head = f.read(1 << 20)  # the file list is at the start
                except OSError:
                    continue
                if b"\0" + name.encode() + b"\0" in head:
                    return vpk
    return None


def source2viewer():
    """Source 2 Viewer's CLI in the cache (fetched from its GitHub release the first time), or None."""
    cli = S2V_DIR / "Source2Viewer-CLI"
    stamp = S2V_DIR / ".version"
    if cli.is_file() and stamp.is_file() and stamp.read_text().strip() == S2V_VERSION:
        return cli
    S2V_DIR.mkdir(parents=True, exist_ok=True)
    tmp = S2V_DIR / "cli.zip.part"
    try:
        socket.setdefaulttimeout(60)
        urllib.request.urlretrieve(S2V_URL, tmp)
        with zipfile.ZipFile(tmp) as z:
            for name in S2V_FILES:  # only the files we know – nothing else from the zip
                if name in z.namelist():
                    (S2V_DIR / name).write_bytes(z.read(name))
        cli.chmod(0o755)
        stamp.write_text(S2V_VERSION)
    except (OSError, zipfile.BadZipFile) as e:
        print(f"Source 2 Viewer gick inte att hämta: {e}", file=sys.stderr)
        return None
    finally:
        tmp.unlink(missing_ok=True)
    return cli if cli.is_file() else None


def glb_to_mesh(glb, out):
    """The physics glTF (Source 2 Viewer's *_physics.glb) as awpy's .mesh: "AWMH", version 1, vertex and triangle
    counts (u32), the vertices (3 × f32, Hammer units – the mesh's own coordinates; the node matrix only turns them
    into glTF's metres, Y up) and the triangles (3 × u32). Clips, ladders and glass are left out. → triangle count."""
    data = Path(glb).read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + size])
    at = 20 + size
    binary = data[at + 8:at + 8 + struct.unpack_from("<I", data, at)[0]]

    def array(index, kind):
        acc = doc["accessors"][index]
        view = doc["bufferViews"][acc["bufferView"]]
        width = {"VEC3": 3, "SCALAR": 1}[acc["type"]]
        fmt = {5126: "f", 5125: "I", 5123: "H", 5121: "B"}[acc["componentType"]]
        step = struct.calcsize(fmt) * width
        stride = view.get("byteStride") or step
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        return [struct.unpack_from("<" + fmt * width, binary, start + i * stride) for i in range(acc["count"])]

    verts, tris = [], []
    for node in doc.get("nodes", []):
        extras = node.get("extras") or {}
        if "mesh" not in node or set(extras.get("InteractAs") or []) & NOT_WALLS \
                or str(extras.get("SurfaceProperty", "")).lower() in SEE_THROUGH:
            continue
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            if prim.get("mode", 4) != 4 or "indices" not in prim:
                continue
            base = len(verts)
            verts += array(prim["attributes"]["POSITION"], "VEC3")
            idx = [i[0] for i in array(prim["indices"], "SCALAR")]
            tris += [(base + idx[k], base + idx[k + 1], base + idx[k + 2]) for k in range(0, len(idx) - 2, 3)]
    if not tris:
        raise ValueError("inga väggar i kartan")
    tmp = Path(out).with_suffix(".part")
    with tmp.open("wb") as f:
        f.write(b"AWMH" + struct.pack("<III", 1, len(verts), len(tris)))
        f.write(b"".join(struct.pack("<3f", *v) for v in verts))
        f.write(b"".join(struct.pack("<3I", *t) for t in tris))
    tmp.replace(out)
    return len(tris)


def cs2_workshop_mesh(addon="", map_name=""):
    """The walls of a workshop map as an awpy .mesh (made once per map version, ~1 min), or None."""
    vpk = cs2_workshop_vpk(addon, map_name)
    if not vpk:
        return None
    WORKSHOP_MESH_DIR.mkdir(parents=True, exist_ok=True)
    out = WORKSHOP_MESH_DIR / f"{vpk.parent.name}-{int(vpk.stat().st_mtime)}.mesh"
    failed = out.with_suffix(".failed")
    if out.is_file():
        return out
    if failed.is_file() and time.time() - failed.stat().st_mtime < WORKSHOP_RETRY:
        return None
    cli = source2viewer()
    if not cli:
        return None
    work = Path(tempfile.mkdtemp(prefix="workshop-", dir=CACHE_DIR))

    def s2v(*args):
        return subprocess.run(["nice", str(cli), *args], capture_output=True, text=True, timeout=900,
                              cwd=work).stdout

    try:
        listed = s2v("-i", str(vpk), "-l")
        inner = re.search(r"^(maps/[^/\s]+\.vpk)\s", listed, re.M)  # the map's own .vpk inside the addon's
        if inner:
            s2v("-i", str(vpk), "--vpk_filepath", inner.group(1), "-o", str(work))
            vpk_in = work / inner.group(1)
            listed = s2v("-i", str(vpk_in), "-l")
        else:
            vpk_in = vpk
        phys = re.search(r"^(maps/\S+/world_physics\.vmdl_c)\s", listed, re.M)
        if not phys:
            raise ValueError("ingen world_physics i kartan")
        s2v("-i", str(vpk_in), "--vpk_filepath", phys.group(1), "-d", "--gltf_export_format", "glb",
            "--gltf_export_extras", "-o", str(work / "walls"))
        glb_to_mesh(work / "walls_physics.glb", out)
        for old in WORKSHOP_MESH_DIR.glob(f"{vpk.parent.name}-*.mesh"):  # an older version of the map
            if old != out:
                old.unlink(missing_ok=True)
        return out
    except (OSError, ValueError, KeyError, struct.error, subprocess.SubprocessError) as e:
        print(f"Workshop-kartans väggar gick inte att göra ({vpk.parent.name}): {e}", file=sys.stderr)
        failed.touch()
        return None
    finally:
        shutil.rmtree(work, ignore_errors=True)

def _seg_dist(a, b, c):
    """Distance from point c to the segment a–b."""
    ab = [b[i] - a[i] for i in range(3)]
    ac = [c[i] - a[i] for i in range(3)]
    ll = sum(x * x for x in ab) or 1.0
    k = max(0.0, min(1.0, sum(ab[i] * ac[i] for i in range(3)) / ll))
    return math.dist(c, [a[i] + k * ab[i] for i in range(3)])


def cs2_demo_aim(dem, raw, a, me):
    """{"ttd": ms (median), "cp": degrees (mean – 15 Nov, compared with Leetify on two Premier matches:
    the median came out ~5° for everyone, the mean is close to Leetify's level), and how many encounters each} or {}.
    Also the cheat check's raw numbers (cs2_suspicion): wallTrack, quickReact/cleanReact, reactMs, snapKills/snapChecked,
    triggerQuick/triggerHeld, arriveQuick/arriveShots, duels, aliveSec – measured with cs2_view_lag."""
    official = raw["map"] and not raw["map"].startswith("workshop/")
    mesh = (cs2_map_mesh(raw["map"]) if official else None) or cs2_workshop_mesh(raw.get("addons", ""), raw["map"])
    if not mesh:
        return {}
    from awpy import VisibilityChecker  # noqa: PLC0415
    from demoparser2 import DemoParser  # noqa: PLC0415
    vc = VisibilityChecker(mesh)
    p = DemoParser(str(dem))
    ends = a["roundEnds"]
    spans = []  # each round from the end of the freeze time to its end
    for f in raw["freeze"]:
        end = next((e for e in ends if e >= f["tick"]), None)
        if end:
            spans.append((f["tick"], end))
    if not spans:
        return {}
    cols = raw.get("ticks")  # everyone's positions: read once, the same for all ten players
    if cols is None:
        df = p.parse_ticks(["X", "Y", "Z", "pitch", "yaw", "duck_amount", "is_alive", "team_num"],
                           ticks=[t for s, e in spans for t in range(s, e + 1)])
        df = df.sort_values("tick")
        cols = {c: df[c].tolist() for c in ("tick", "X", "Y", "Z", "pitch", "yaw")}
        cols.update(steamid=[_sid(v) for v in df["steamid"].tolist()], duck_amount=[_float(v) for v in df["duck_amount"].tolist()],
                    is_alive=[_flag(v) for v in df["is_alive"].tolist()], team_num=[_int(v) for v in df["team_num"].tolist()])
        del df
        raw["ticks"] = cols
    smokes, started = [], {}
    try:
        for r in p.parse_event("smokegrenade_detonate").to_dict("records"):
            started[r["entityid"]] = (r["tick"], (r["x"], r["y"], r["z"] + 60))
        for r in p.parse_event("smokegrenade_expired").to_dict("records"):
            if r["entityid"] in started:
                t0, c = started.pop(r["entityid"])
                smokes.append((t0, r["tick"], c))
    except Exception:  # noqa: BLE001 – no smokes
        pass
    smokes += [(t0, 10 ** 9, c) for t0, c in started.values()]
    my_hits = {}
    for h in raw["hurts"]:
        if h["attacker"] == me and h["victim"] != me:
            my_hits.setdefault(h["victim"], []).append(h["tick"])
    gun_hits = {}  # the same with guns only (TTD and sikte)
    for h in raw["hurts"]:
        if h["attacker"] == me and h["victim"] != me and not NOT_GUNS.search(h["weapon"]):
            gun_hits.setdefault(h["victim"], []).append(h["tick"])
    my_fires = sorted(f["tick"] for f in raw["fires"] if f["who"] == me and not NO_SHOT_STATS.search(f["weapon"]))
    seen_at, cp, ttd, react, fight = {}, [], [], [], set()
    part_at, sight, turning = {}, set(), {}  # enemy → last tick any part of him was in sight; those ticks; hit tick → views when seen
    # the cheat check (cs2_suspicion): following hidden enemies, reactions without a shot just before, snaps at kills
    tracks, wall_ticks, clean_react, steps, alive = {}, set(), [], {}, [0]
    lag, trail, eyes, shown_at = raw.get("lag", {}).get(me, VIEW_LAG), {}, {}, {}
    arrive, duels = [0, 0], []  # shots after a turn: [as the crosshair arrived, all]; the ones to look at
    last_view = [None, None]  # tick, view
    # triggerbot: your first shots while on an enemy who walked into a still crosshair – how long had you been on him?
    first_shots = {f["tick"] for f in raw["fires"] if f["who"] == me and f.get("n") == 0
                   and not NO_SHOT_STATS.search(str(f["weapon"]))}
    on_since, views, trigger = {}, {}, [0, 0]  # enemy → first tick on him; tick → view; [quick, held]
    # each kill's first hit on him (within 3 s): a snap is the crosshair jumping onto him just before it
    my_kills = []
    for dth in raw["deaths"]:
        if dth["killer"] == me and dth["victim"] not in (me, ""):
            hits = [h["tick"] for h in raw["hurts"] if h["attacker"] == me and h["victim"] == dth["victim"]
                    and dth["tick"] - 3 * TICKRATE <= h["tick"] <= dth["tick"]]
            my_kills.append(min(hits) if hits else dth["tick"])

    def on_screen(sid, tick):
        """The enemy's head as you saw it on this tick (the cheat check)."""
        t = math.floor(tick - lag)
        r0, r1 = trail.get(t, {}).get(sid), trail.get(t + 1, {}).get(sid)
        if not r0 or not r1 or any(v != v for v in r0[:5] + r1[:5]):
            return None
        k = tick - lag - t
        x, y, z, duck = (r0[i] + k * (r1[i] - r0[i]) for i in (0, 1, 2, 5))
        yaw = math.radians(r0[4])
        return (x + HEAD_FWD * math.cos(yaw), y + HEAD_FWD * math.sin(yaw), z + EYE - DUCK * duck)

    def off_by(tick, point):
        """(degrees from the crosshair to a point, the distance)"""
        eye = eyes[tick]
        d = math.dist(eye, point) or 1.0
        return _deg(views[tick], tuple((point[i] - eye[i]) / d for i in range(3))), d

    def off_body(tick, head):
        return min(off_by(tick, (head[0], head[1], head[2] - down))[0] for down in BODY_LINE)

    def in_smoke(tick, eye, point):
        return any(t0 <= tick <= t1 and _seg_dist(eye, point, c) < SMOKE_RADIUS for t0, t1, c in smokes)

    def any_part(tick, head):
        """Is some of him in sight (head, shoulders, hips)?"""
        eye = eyes[tick]
        if in_smoke(tick, eye, head):
            return False
        dx, dy = head[0] - eye[0], head[1] - eye[1]
        flat = math.hypot(dx, dy) or 1.0
        return any(vc.is_visible(eye, (head[0] - dy / flat * side, head[1] + dx / flat * side, head[2] - down))
                   for side, down in ((0, 0), (13, 12), (-13, 12), (8, 34), (-8, 34)))

    def turned_shot(tick, heads):
        """A first shot after turning onto an enemy: did it go off as the crosshair arrived?"""
        near = sorted((off_body(tick, head), sid) for sid, head in heads.items() if off_by(tick, head)[0] < 25)
        sid = next((s for off, s in near if off < 12 and any_part(tick, heads[s])), None)
        if sid is None:
            return
        off, d = off_by(tick, heads[sid])
        limit = max(0.4, math.degrees(math.atan(BODY_W / d)))
        if off_body(tick, heads[sid]) > limit:
            return
        turn = max((off_by(t, h)[0] for t in range(tick - TURN_TICKS, tick)
                    if t in views and (h := on_screen(sid, t))), default=off) - off
        if turn < TURN_DEG:
            return
        came = next((t for t in range(tick, tick - ARRIVE_TICKS, -1)  # the tick it reached him, if just now
                     if t - 1 in views and (h := on_screen(sid, t - 1)) and off_body(t - 1, h) > limit), None)
        arrive[1] += 1
        arrive[0] += came is not None
        if came is not None and turn >= DUEL_DEG and any(tick <= t <= tick + 1 for t in my_hits.get(sid, [])):
            top = max(steps.get(t, 0.0) for t in range(came - 10, came + 1))
            if top and steps.get(came, 0.0) >= DUEL_BRAKE * top:
                duels.append({"round": 1 + sum(e < tick for e in ends), "vs": raw["players"].get(sid, ""),
                              "tick": tick, "deg": round(turn)})

    def cheat_tick(tick, team, rows):
        """The cheat check's part of a tick: every enemy where you saw him, not where the server had him."""
        eye, view, before, heads, now_on = eyes[tick], views[tick], trail.get(tick - DEAD_SLACK, {}), {}, set()
        for sid, row in rows.items():
            if sid == me or row[7] in (team, 0, 1) or not (row[6] or before.get(sid, row)[6]):
                continue
            head = on_screen(sid, tick)
            if head is None:
                continue
            heads[sid] = head
            angle, d = off_by(tick, head)
            if angle <= max(ON_MIN_DEG, math.degrees(math.atan(HEAD_R / d))) or (
                    angle < 15 and off_by(tick, (head[0], head[1], head[2] - CHEST_DOWN))[0]
                    <= max(ON_MIN_DEG, math.degrees(math.atan(BODY_R / d)))):
                now_on.add(sid)
            if angle > AIM_FOV:
                tracks.pop(sid, None)
                continue
            if not vc.is_visible(eye, head) or in_smoke(tick, eye, head):
                # hidden: is the crosshair following him through the wall/smoke?
                if angle <= WALL_DEG and d >= WALL_MIN_DIST:
                    bearing = tuple((head[i] - eye[i]) / d for i in range(3))
                    tr = tracks.get(sid)
                    if not tr or tick - tr[2] > WALL_GAP:
                        tr = tracks[sid] = [tick, bearing, tick]
                    tr[2] = tick
                    if tick - tr[0] >= TRACK_TICKS and _deg(tr[1], bearing) >= TRACK_MOVE:
                        wall_ticks.update(range(tr[0], tick + 1))
                else:
                    tracks.pop(sid, None)
                continue
            tracks.pop(sid, None)
            if tick - shown_at.get(sid, -10 ** 9) > AIM_GAP:  # he came into sight: how long to your first shot?
                i = bisect.bisect_left(my_fires, tick)
                # clean = no shot of yours in the half second before (spraying/prefiring is not a reaction)
                if i < len(my_fires) and my_fires[i] <= tick + TTD_WINDOW \
                        and not (i > 0 and my_fires[i - 1] >= tick - CLEAN_BEFORE):
                    clean_react.append((my_fires[i] - tick) * 1000 / TICKRATE)
            shown_at[sid] = tick
        for sid in list(on_since):
            if sid not in now_on:
                del on_since[sid]
        if tick in first_shots:
            still = views.get(tick - TRIGGER_STILL_TICKS)
            if now_on and still is not None and _deg(still, view) < TRIGGER_STILL_DEG:  # he walked into your crosshair
                trigger[1] += 1
                trigger[0] += min(tick - on_since.get(sid, tick) for sid in now_on) <= TRIGGER_QUICK_TICKS
            turned_shot(tick, heads)
        for sid in now_on:
            on_since.setdefault(sid, tick)

    def peeks(eye, head):
        """The head is hidden: is a shoulder, the hips or the feet in sight?"""
        dx, dy = head[0] - eye[0], head[1] - eye[1]
        flat = math.hypot(dx, dy) or 1.0
        return any(vc.is_visible(eye, (head[0] - dy / flat * side, head[1] + dx / flat * side, head[2] - down))
                   for side, down in SIGHT_PARTS)

    def tick_done(tick, rows):
        trail[tick] = rows
        trail.pop(tick - TRAIL, None)
        mine = rows.get(me)
        if not mine or not mine[6]:
            seen_at.clear()
            part_at.clear()
            shown_at.clear()
            tracks.clear()
            on_since.clear()
            views.clear()
            eyes.clear()
            last_view[0] = None
            return
        x, y, z, pitch, yaw, duck, alive_now, team = mine[:8]
        if x != x or pitch != pitch:
            return
        alive[0] += 1
        eye = (x, y, z + EYE - DUCK * duck)
        pr, yr = math.radians(pitch), math.radians(yaw)
        view = (math.cos(pr) * math.cos(yr), math.cos(pr) * math.sin(yr), -math.sin(pr))
        if last_view[0] == tick - 1:  # how far the crosshair moved since the tick before
            steps[tick] = _deg(view, last_view[1])
        last_view[0], last_view[1] = tick, view
        views[tick], eyes[tick] = view, eye
        views.pop(tick - TRAIL, None)
        eyes.pop(tick - TRAIL, None)
        cheat_tick(tick, team, rows)
        cp.extend(_deg(seen, view) for seen in turning.pop(tick, []))
        for sid, (ex, ey, ez, _p, _y, educk, ealive, eteam) in rows.items():
            if sid == me or not ealive or eteam in (team, 0, 1) or ex != ex or ey != ey or ez != ez:
                continue  # NaN: a player the server didn't send you (a demo you recorded yourself)
            head = (ex, ey, ez + EYE - DUCK * educk)
            d = math.dist(eye, head) or 1.0
            cosang = sum(view[i] * (head[i] - eye[i]) / d for i in range(3))
            angle = math.degrees(math.acos(max(-1.0, min(1.0, cosang))))
            if angle > AIM_FOV or in_smoke(tick, eye, head):
                continue
            seen = vc.is_visible(eye, head)
            if seen or peeks(eye, head):
                gap, part_at[sid] = tick - part_at.get(sid, -10 ** 9), tick
                sight.add(tick)
                if gap > CP_GAP:  # you see him: your first hit on him from here
                    # in a demo you recorded yourself the other team has no names: any nameless hit
                    hit = next((t for t in sorted(gun_hits.get(sid, []) + gun_hits.get("", [])) if tick <= t <= tick + HIT_WINDOW),
                               None)
                    if hit is not None:
                        if hit > tick:
                            turning.setdefault(hit, []).append(view)
                        else:
                            cp.append(0.0)
                        if gap > TTD_GAP:
                            ttd.append((hit - tick) * 1000 / TICKRATE)
            if not seen:
                continue
            if tick - seen_at.get(sid, -10 ** 9) > AIM_GAP:  # a new encounter
                # reaction time: seen → your first shot
                i = bisect.bisect_left(my_fires, tick)
                if i < len(my_fires) and my_fires[i] <= tick + TTD_WINDOW:
                    react.append((my_fires[i] - tick) * 1000 / TICKRATE)
            seen_at[sid] = tick
            fight.add(tick)

    rows, cur = {}, None
    c = cols
    for i in range(len(c["tick"])):
        t = c["tick"][i]
        if t != cur:
            if cur is not None:
                tick_done(cur, rows)
            rows, cur = {}, t
        rows[c["steamid"][i]] = (c["X"][i], c["Y"][i], c["Z"][i], c["pitch"][i], c["yaw"][i],
                                 c["duck_amount"][i], c["is_alive"][i], c["team_num"][i])
    if cur is not None:
        tick_done(cur, rows)
    snaps = [max((steps.get(t, 0.0) for t in range(k - SNAP_BEFORE, k + 1)), default=0.0) for k in my_kills]
    return {"ttd": round(statistics.median(ttd)) if ttd else None, "ttdCount": len(ttd),
            "cp": round(statistics.fmean(cp), 1) if cp else None, "cpCount": len(cp),
            "reaction": round(statistics.median(react)) if react else None, "reactionCount": len(react),
            "wallTrack": round(len(wall_ticks) / TICKRATE, 1), "aliveSec": round(alive[0] / TICKRATE),
            "quickReact": sum(r < FAST_REACT_MS for r in clean_react), "cleanReact": len(clean_react),
            "reactMs": round(statistics.median(clean_react)) if clean_react else None,
            "snapKills": sum(st >= SNAP_DEG for st in snaps), "snapChecked": len(snaps),
            "triggerQuick": trigger[0], "triggerHeld": trigger[1],
            "arriveQuick": arrive[0], "arriveShots": arrive[1], "duels": duels,
            **cs2_demo_shots(raw, me, fight, sight)}


def cs2_demo_shots(raw, me, fight=None, sight=None):
    """Your shots in fights: first-shot accuracy (the spray's first bullet hits, every gun but
    shotguns – our own measure), spray accuracy and counter-strafe (Leetify's definitions, see RIFLES).
    A hit = your player_hurt on the same tick with the same gun.
    fight = ticks with an enemy's head in sight (cs2_demo_aim), else near one of your hits; sight = with any part of
    one in sight (the spray: from the third bullet, 29 Dec)."""
    def gun(w):
        w = str(w or "").removeprefix("weapon_")
        return SAME_GUN.get(w, w)

    hits = {}  # tick → the guns that hit someone else then
    for h in raw["hurts"]:
        if h["attacker"] == me and h["victim"] != me:
            hits.setdefault(h["tick"], []).append(gun(h["weapon"]))
    hit_ticks = sorted(hits)

    def in_fight(t):
        if fight is not None:
            return any(t - k in fight for k in range(FIGHT_SLACK + 1))
        i = bisect.bisect_left(hit_ticks, t - TICKRATE)
        return i < len(hit_ticks) and hit_ticks[i] <= t + TICKRATE

    def spray_hits():
        """Hit or not for each shot that counts in your rifle sprays."""
        sprays, cur = [], []
        for f in sorted((f for f in raw["fires"] if f["who"] == me), key=lambda f: f["tick"]):
            if str(f["weapon"]).removeprefix("weapon_") not in RIFLES:
                continue
            n, t = f.get("n") or 0, f["tick"]
            if n == 0 and cur:
                sprays.append(cur)
                cur = []
            seen = any(t - k in sight for k in range(SPRAY_SLACK + 1)) if sight is not None else in_fight(t)
            cur.append((n >= SPRAY_FROM and seen, any(x in gun_hit for x in (t, t + 1))))
        return [hit for sp in sprays + [cur] if len(sp) >= SPRAY_MIN for counts, hit in sp if counts]

    gun_hit = {t for t, guns in hits.items() if any(not NOT_GUNS.search(g) for g in guns)}
    spray = spray_hits()
    first = [0, 0]
    strafe = [0, 0]
    for f in sorted((f for f in raw["fires"] if f["who"] == me), key=lambda f: f["tick"]):
        name = str(f["weapon"]).removeprefix("weapon_")
        if NO_SHOT_STATS.search(name) or not in_fight(f["tick"]):
            continue
        g = gun(name)
        hit = False
        for t in (f["tick"], f["tick"] + 1):
            if g in hits.get(t, []):
                hits[t].remove(g)  # one bullet, one hit
                hit = True
                break
        n = f.get("n") or 0
        if n == 0:
            first[0] += hit
            first[1] += 1
        if name not in RIFLES:
            continue
        if f.get("duck", 0) < CROUCHED:
            strafe[0] += f.get("speed", 0) < STILL * MAX_SPEED.get(name, 240)
            strafe[1] += 1
    return {"firstShot": round(100 * first[0] / first[1]) if first[1] >= 5 else None, "firstShots": first[1],
            "spray": round(100 * sum(spray) / len(spray)) if len(spray) >= 10 else None, "sprayShots": len(spray),
            "strafe": round(100 * strafe[0] / strafe[1]) if strafe[1] >= 5 else None, "strafeShots": strafe[1]}


PLAYER_KEYS = ("kills", "deaths", "assists", "kd", "adr", "kast", "hs", "entryWon", "entryLost", "trades",
               "clutchWon", "clutches", "ttd", "cp", "reaction", "firstShot", "spray", "strafe",
               "wallTrack", "aliveSec", "quickReact", "cleanReact", "reactMs", "snapKills", "snapChecked",
               "triggerQuick", "triggerHeld", "arriveQuick", "arriveShots", "duels")
# When a sign counts (22 Nov, from the user's own 7 demos – 40 players with numbers: following hidden enemies 0.5–3.7 %
# of the time alive, at most 12 % reactions under 150 ms, no jump over 10° per tick just before a first hit)
SUSPECT_MIN_ALIVE = 120   # seconds alive before following through walls is judged
SUSPECT_WALL = 0.045      # … this share of the time alive, and at least …
SUSPECT_WALL_X = 2.0      # … this many times the others' median
SUSPECT_FAST = 0.25       # reactions under FAST_REACT_MS …
SUSPECT_FAST_MS = 270     # … and the median at most this (29 Dec, 110 players in 11 demos: 3 of them)
SUSPECT_FAST_MIN = 15     # … out of at least this many clean ones
SUSPECT_SNAP = 0.2        # kills that began with a snap …
SUSPECT_SNAP_MIN = 3      # … at least this many
SUSPECT_TRIGGER = 0.5     # quick shots into a still crosshair (the user's Premier friends: 20–29 %) …
SUSPECT_TRIGGER_MIN = 15  # … out of at least this many (the user's decision: enough shots, else no sign)
SUSPECT_TRIGGER_X = 2.0   # … and this many times the others' median
SUSPECT_ARRIVE = 0.9      # shots after a turn that went off as the crosshair arrived (others 40 %, at most 80 %) …
SUSPECT_ARRIVE_MIN = 6    # … out of at least this many


def _pct(x):
    return f"{100 * x:.1f}".rstrip("0").rstrip(".").replace(".", ",") + " %"


def cs2_suspicion(players):
    """Each player's suspect level – "hög" (two signs or more), "medel" (one), "låg" (none), None (nothing could be
    measured: no map geometry) – and the reasons in plain Swedish, each compared with the others in the match.
    Never a verdict: a good player can trip one sign; it takes several for "hög"."""
    def share(p, part, whole, least):
        return p[part] / p[whole] if p.get(part) is not None and (p.get(whole) or 0) >= least else None

    wall = [share(p, "wallTrack", "aliveSec", SUSPECT_MIN_ALIVE) for p in players]
    fast = [share(p, "quickReact", "cleanReact", SUSPECT_FAST_MIN) for p in players]
    snap = [share(p, "snapKills", "snapChecked", SUSPECT_SNAP_MIN) for p in players]
    trig = [share(p, "triggerQuick", "triggerHeld", SUSPECT_TRIGGER_MIN) for p in players]
    turned = [share(p, "arriveQuick", "arriveShots", SUSPECT_ARRIVE_MIN) for p in players]

    def others(xs, i):
        rest = [x for j, x in enumerate(xs) if j != i and x is not None]
        return statistics.median(rest) if rest else None

    for i, p in enumerate(players):
        why = []
        w, ow = wall[i], others(wall, i)
        if w is not None and w >= SUSPECT_WALL and (ow is None or w >= SUSPECT_WALL_X * ow):
            why.append(f"siktet följde fiender bakom väggar eller rök i {p['wallTrack']:g} s".replace(".", ",")
                       + f" ({_pct(w)} av tiden vid liv; de andra i matchen: {_pct(ow) if ow is not None else '–'})")
        f, of = fast[i], others(fast, i)
        if f is not None and f >= SUSPECT_FAST and (p.get("reactMs") or 10 ** 9) <= SUSPECT_FAST_MS:
            why.append(f"{p['quickReact']} av {p['cleanReact']} reaktioner under {FAST_REACT_MS} ms, hälften under "
                       f"{p['reactMs']} ms – människor behöver oftast 200 ms eller mer (under {FAST_REACT_MS} ms för de "
                       f"andra i matchen: {_pct(of) if of is not None else '–'})")
        sn = snap[i]
        if sn is not None and sn >= SUSPECT_SNAP and p["snapKills"] >= SUSPECT_SNAP_MIN:
            why.append(f"{p['snapKills']} av {p['snapChecked']} kills började med ett blixtsnabbt ryck rakt på fienden")
        tq, ot = trig[i], others(trig, i)
        if tq is not None and tq >= SUSPECT_TRIGGER and (not ot or tq >= SUSPECT_TRIGGER_X * ot):
            why.append(f"{p['triggerQuick']} av {p['triggerHeld']} skott kom inom 31 ms efter att fienden gick in i ett stilla "
                       f"sikte – som en triggerbot; människor behöver oftast 150 ms (de andra i matchen: "
                       f"{_pct(ot) if ot is not None else '–'})")
        ar, oa = turned[i], others(turned, i)
        if ar is not None and ar >= SUSPECT_ARRIVE:
            why.append(f"{p['arriveQuick']} av {p['arriveShots']} skott efter en vridning gick i samma ögonblick som siktet "
                       f"nådde fienden – som när ett program skjuter"
                       + (f" (de andra i matchen: {_pct(oa)})" if oa is not None else ""))
        signs = len(why)
        through = (p.get("smokeKills") or 0) + (p.get("wallKills") or 0)
        if signs and (p.get("kills") or 0) >= 5 and through >= max(3, 0.3 * p["kills"]):
            why.append(f"{through} av {p['kills']} kills genom rök eller vägg")
        measured = any(x is not None for x in (w, f, sn, tq, ar))
        p["suspect"] = ("hög" if signs >= 2 else "medel" if signs else "låg") if measured else None
        p["suspectWhy"] = why
    return players


def cs2_demo_players(dem, raw, me, my_stats):
    """Everyone in the match with the same numbers as yours (22 Oct, the user's wish: shown under
    the match in CS2 Stats; only yours go into the averages). team = "mine"/"theirs"; ~1 s each."""
    first = raw["freeze"][0]["players"] if raw["freeze"] else {}
    my_team = (first.get(me) or [0])[0]
    out = []
    for sid, name in raw["players"].items():
        team = (first.get(sid) or [0])[0]
        if team not in (2, 3):  # spectators, GOTV
            continue
        kills = [d for d in raw["deaths"] if d["killer"] == sid and d["victim"] not in (sid, "")]
        if sid == me:
            st = my_stats
        else:
            try:
                a = cs2_demo_analyse(raw, sid)
                st = dict(a["stats"])
                try:
                    st.update(cs2_demo_aim(dem, raw, a, sid))
                except Exception:  # noqa: BLE001
                    pass
                if "firstShot" not in st:
                    st.update(cs2_demo_shots(raw, sid))
            except Exception:  # noqa: BLE001 – one player's numbers; the others still count
                continue
        out.append({"name": name, "me": sid == me, "team": "mine" if team == my_team else "theirs",
                    **{k: st.get(k) for k in PLAYER_KEYS},
                    "smokeKills": sum(d["smoke"] for d in kills), "wallKills": sum(d["wall"] for d in kills)})
    out.sort(key=lambda p: (p["team"] != "mine", -(p.get("adr") or 0), -(p.get("kills") or 0)))
    return cs2_suspicion(out)


def cs2_demo_fits(meta, a):
    """Is this demo the match of the video? Same map, you in it, and the same score."""
    if a["map"] and meta.get("map") and a["map"] != meta["map"]:
        return False
    score = re.findall(r"\d+", meta.get("score") or "")
    if len(score) == 2:
        return [int(score[0]), int(score[1])] == a["score"]
    return True


def cs2_demo_offset(meta, a):
    """Video seconds = tick / 64 + offset. The round ends and your kills are in both (GSI
    marked them in the video), paired from the end – a recording that started late (you
    reconnected) misses the first rounds, not the last. None if they don't agree."""
    diffs = []
    for kind, ticks in (("round", a["roundEnds"]), ("kill", [k["tick"] for k in a["kills"]])):
        ts = sorted(m["t"] for m in meta.get("markers", []) if m["kind"] == kind)
        diffs += [t - tick / TICKRATE for t, tick in zip(reversed(ts), reversed(ticks))]
    if len(diffs) < 3:
        return None
    med = statistics.median(diffs)
    good = [d for d in diffs if abs(d - med) <= ALIGN_SLACK]
    if len(good) < max(3, len(diffs) / 2):
        return None
    return statistics.median(good)


def cs2_kill_detail(k):
    parts = [weapon_name(k["weapon"])]
    parts += [t for flag, t in (("noscope", "noscope"), ("wall", "genom vägg"), ("smoke", "genom rök"),
                                ("blind", "bländad"), ("entry", "entry"), ("trade", "trade")) if k.get(flag)]
    return " · ".join(parts)


def cs2_demo_apply(meta_path, dem, a, offset):
    """The demo's knowledge into the match: weapon etc. on the kill marks, a clip per won
    clutch, the numbers on the card; then the whole video goes (as after the clips). Returns
    the text for the notification."""
    meta_path = Path(meta_path)
    meta = json.loads(meta_path.read_text())
    folder, video = meta_path.parent, meta_path.parent / meta["file"]
    # the kill marks get the weapon, wallbang, smoke, entry, trade
    marks = meta.get("markers", [])
    for k in a["kills"]:
        t = k["tick"] / TICKRATE + offset
        near = [m for m in marks if m["kind"] == "kill" and abs(m["t"] - t) <= ALIGN_SLACK and "·" not in m["text"].replace(" · HS", "")]
        if near:
            m = min(near, key=lambda m: abs(m["t"] - t))
            m["text"] += " · " + cs2_kill_detail(k)
    made = []
    if video.is_file():
        base = Path(meta["file"]).stem
        dur = meta.get("duration") or video_length(video)
        ends = [e / TICKRATE + offset for e in a["roundEnds"]]
        for c in a["clutches"]:
            if not c["won"]:
                continue
            r = c["round"] - 1
            round_start = ends[r - 1] if r > 0 else 0
            start = max(c["start"] / TICKRATE + offset - CLUTCH_BEFORE, round_start, 0)
            end = min(c["end"] / TICKRATE + offset + CLUTCH_AFTER, dur)
            label = f"Clutch 1v{c['vs']}"
            dest = folder / (safe_name(f"{base} – {label} runda {c['round']}") + video.suffix)
            if end - start < 1 or not cut_copy(video, start, end, dest):
                continue
            length = video_length(dest)
            lead = length - (end - start)
            cm = [{"t": round(m["t"] - start + lead, 2), "kind": m["kind"], "text": m["text"]}
                  for m in marks if m["kind"] in ("kill", "death") and start <= m["t"] <= end]
            data = {k: meta.get(k) for k in ("name", "difficulty", "result", "score", "tracks", "codec", "fps",
                                             "player", "map", "mode")}
            data.update(file=dest.name, kind="cs2clip", parent=meta["file"], clip=label, round=c["round"],
                        started=meta["started"] + start, fight=length, duration=length, fightStart=0, markers=cm)
            dest.with_suffix(".json").write_text(json.dumps(data, ensure_ascii=False, indent=1))
            make_thumb(dest, min(max((cm[0]["t"] if cm else 1) - 0.5, 0), max(length - 0.5, 0)), dest.with_suffix(".jpg"))
            made.append(dest.name)
    data = json.loads(meta_path.read_text())
    data.update(markers=marks, demo="done", demoFile=str(dem), demoStats=a["stats"], demoRounds=a["perRound"],
                demoPlayers=a.get("players", []), demoServer=a.get("server", ""))
    meta_path.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    cs2_history_add([data])
    cs2_drop_match_video(meta_path)
    won = sum(c["won"] for c in a["clutches"])
    text = f"Demon för {meta.get('name', 'matchen')} är läst"
    return text + (f" – {won} {'clutch' if won == 1 else 'clutchar'}" if won else f" – ADR {a['stats']['adr']:g}")


def cs2_drop_match_video(meta_path):
    """The whole match's video goes when it has clips, unless kept (Behåll hela matchen /
    Spara för alltid)."""
    meta_path = Path(meta_path)
    data = json.loads(meta_path.read_text())
    video = meta_path.parent / data["file"]
    if (data.get("keep") or load_config().get("cs2KeepMatch") or not video.is_file()
            or not match_clips(meta_path.parent, data["file"])):
        return False
    video.unlink(missing_ok=True)
    data["videoRemoved"] = True
    meta_path.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    return True


def cs2_demo_skip(meta_path, expired=False):
    """Klar utan demo (or 3 days passed): the clips and the card stay, the whole video goes."""
    set_meta(meta_path, demo="expired" if expired else "none")
    cs2_drop_match_video(Path(meta_path).with_suffix(".json"))


def cs2_demo_run(dem, meta_path=None):
    """Reads a demo and gives it to its match: the one given (picked by hand), else the
    waiting match it fits. {"match": file, "text": …} or {"error": …} or {"match": None}."""
    if not demoparser_ok():
        return {"error": "demoparser2 saknas – den kommer med nästa GOBLINCAKES-uppdatering."}
    try:
        raw = cs2_demo_load(dem)
    except Exception as e:  # noqa: BLE001 – a broken or unknown demo
        return {"error": f"Kunde inte läsa demon: {e}"}
    if meta_path:
        candidates = [json.loads(Path(meta_path).with_suffix(".json").read_text())]
        candidates[0]["path"] = str(Path(meta_path).with_suffix(".json"))
    else:
        mtime = Path(dem).stat().st_mtime
        candidates = [dict(v, path=str(Path(v["path"]).with_suffix(".json"))) for v in cs2_waiting(load_config()["folder"])
                      if v.get("started", 0) <= mtime]
    why = "Demon passar ingen match som väntar."
    demo_map = raw.get("map", "")
    for meta in reversed(candidates):  # the newest match first
        me = cs2_demo_me(raw, meta.get("steamid", ""), meta.get("player", ""))
        if not me:
            why = f"Hittar inte {meta.get('player') or 'dig'} i demon."
            continue
        # A demo you record yourself has no map name (DatHost, 31 Oct): the video's, from GSI – the map
        # geometry for time to damage and crosshair placement goes by it
        raw["map"] = demo_map or meta.get("map", "")
        a = cs2_demo_analyse(raw, me)
        if not cs2_demo_fits(meta, a):
            why = (f"Demon är {cs2_map_name(a['map'])} {a['score'][0]}–{a['score'][1]}, "
                   f"matchen {meta.get('name', '')} {meta.get('score', '')}.")
            continue
        offset = cs2_demo_offset(meta, a)
        if offset is None:
            why = "Demons tider stämmer inte med filmens (rundorna och dina kills)."
            continue
        try:
            a["stats"].update(cs2_demo_aim(dem, raw, a, me))
        except Exception:  # noqa: BLE001 – the rest of the numbers still count
            pass
        if "firstShot" not in a["stats"]:  # no map geometry: the shots near your hits
            a["stats"].update(cs2_demo_shots(raw, me))
        a["players"] = cs2_demo_players(dem, raw, me, a["stats"])
        a["server"] = raw.get("server", "")
        return {"match": meta["file"], "text": cs2_demo_apply(meta["path"], dem, a, offset)}
    return {"error": why} if meta_path else {"match": None, "why": why}


def cs2_demo_recheck(meta_path):
    """A match read before the numbers were counted another way (the cheat check 22 Nov, ADR, TTD, sikte and spray 29 Dec):
    its demo is read again – demoPlayers, and RECHECK_KEYS of yours; the rest, the clips and the video stay as they are.
    {"match": file, "text": …} or {"error": …}."""
    if not demoparser_ok():
        return {"error": "demoparser2 saknas."}
    meta_path = Path(meta_path).with_suffix(".json")
    data = json.loads(meta_path.read_text())
    dem = data.get("demoFile")
    if not dem or not Path(dem).is_file():
        return {"error": "Demon finns inte kvar."}
    try:
        raw = cs2_demo_load(dem)
    except Exception as e:  # noqa: BLE001
        return {"error": f"Kunde inte läsa demon: {e}"}
    me = cs2_demo_me(raw, data.get("steamid", ""), data.get("player", ""))
    if not me:
        return {"error": f"Hittar inte {data.get('player') or 'dig'} i demon."}
    raw["map"] = raw.get("map") or data.get("map", "")
    a = cs2_demo_analyse(raw, me)
    mine = dict(data.get("demoStats") or a["stats"])
    aim = {}
    try:
        aim = cs2_demo_aim(dem, raw, a, me)
        mine.update({k: aim.get(k) for k in SUSPECT_KEYS})
        a["stats"].update(aim)
    except Exception:  # noqa: BLE001 – no map geometry: the others' numbers still count
        pass
    # read when the map's walls were missing (Inferno after 19 Nov): your TTD, sikte, shots as a normal read gives them
    fill = mine.get("cp") is None and aim.get("cp") is not None
    if fill:
        mine.update(aim)
    again = {k: a["stats"][k] for k in RECHECK_KEYS if k in a["stats"]}
    mine.update(again)
    players = cs2_demo_players(dem, raw, me, mine)
    data = json.loads(meta_path.read_text())  # again: the service may have written meanwhile
    data["demoPlayers"] = players
    if data.get("demoStats"):
        data["demoStats"].update(aim if fill else {}, **again)
        for old, new in zip(data.get("demoRounds") or [], a["perRound"]):
            old["dmg"] = new["dmg"]
    meta_path.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    cs2_history_add([data])
    flagged = [f"{p['name']} ({p['suspect']})" for p in players if p.get("suspect") in ("medel", "hög")]
    measured = any(p.get("suspect") for p in players)
    return {"match": data.get("file"), "text": f"{data.get('name', '')} {data.get('score', '')}: "
            + (", ".join(flagged) if flagged else "ingen misstänkt" if measured else "kunde inte mätas (kartans väggar saknas)")}


SUSPECT_KEYS = ("wallTrack", "aliveSec", "quickReact", "cleanReact", "reactMs", "snapKills", "snapChecked", "triggerQuick",
                "triggerHeld", "arriveQuick", "arriveShots", "duels")
RECHECK_KEYS = ("adr", "heDmg", "fireDmg", "ttd", "ttdCount", "cp", "cpCount", "spray", "sprayShots")


# ---------------------------------------------------------------- videos

def safe_name(text):
    return re.sub(r'[/\\:*?"<>|]', "", text).strip() or "WoW"


def video_files(folder, grouped=False):
    """Every video, newest first. A CS2 match whose video was removed after the clips stays
    (size 0) for its card. grouped (the window): a match's clips under it ("clips"), not on
    their own."""
    folder = Path(folder)
    out = []
    for meta in sorted(folder.glob("*.json"), reverse=True):
        try:
            data = json.loads(meta.read_text())
        except (OSError, ValueError):
            continue
        video = folder / data.get("file", "")
        if not video.is_file() and not data.get("videoRemoved"):
            continue
        if data.get("kind") in ("cs2", "cs2clip"):
            data["name"] = cs2_shown_name(data.get("name", ""))
        data["path"] = str(video)
        data["size"] = video.stat().st_size if video.is_file() else 0
        thumb = meta.with_suffix(".jpg")
        data["thumb"] = str(thumb) if thumb.exists() else ""
        out.append(data)
    out.sort(key=lambda v: v.get("started", 0), reverse=True)
    if grouped:
        matches = {v["file"]: v for v in out if v.get("kind") == "cs2"}
        for v in sorted(out, key=lambda v: (v.get("clip") != "Alla kills", v.get("started", 0))):
            if v.get("parent") in matches:
                matches[v["parent"]].setdefault("clips", []).append(v)
        out = [v for v in out if v.get("parent") not in matches]
        out = [v for v in out if not (v.get("videoRemoved") and not v.get("clips"))]
    return out


def match_clips(folder, match_file):
    return [v for v in video_files(folder) if v.get("parent") == match_file]


def folder_mtime(folder):
    """When a file was last added to or removed from the videos folder (0 = no folder)."""
    try:
        return Path(folder).stat().st_mtime
    except OSError:
        return 0


def set_meta(video_path, **fields):
    """Change fields in a video's .json."""
    meta = Path(video_path).with_suffix(".json")
    data = json.loads(meta.read_text())
    data.update(fields)
    tmp = meta.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    tmp.replace(meta)


# ---------------------------------------------------------------- YouTube
# The video is cut and made ready here; then either YouTube Studio in the browser (13 Oct,
# the user's choice – title and description are ready to paste) or, when you have signed in,
# straight up with the API (yt_upload below, 15 Oct).

YT_RESULT = {"kill": "Kill", "wipe": "Wipe", "timed": "i tid", "depleted": "för sent",
             "win": "vinst", "loss": "förlust", "done": "klar", "tie": "oavgjort"}
SV_MONTHS = ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]


def yt_clock(sec):
    sec = max(0, int(sec))
    h, m, s = sec // 3600, sec // 60 % 60, sec % 60
    return f"{h}:{m:02d}:{s:02d}" if h else f"{m}:{s:02d}"


SHORT_URLS = CACHE_DIR / "short-urls.json"  # long → is.gd link, so a video always gets the same one


def short_url(url):
    """YouTube shows only the start of a long link in the description ("…/reports/Y83qH...",
    29 Oct) – is.gd makes it short enough to show whole. No answer: the long link."""
    try:
        known = json.loads(SHORT_URLS.read_text())
    except (OSError, ValueError):
        known = {}
    if url in known:
        return known[url]
    import urllib.parse
    import urllib.request
    try:
        with urllib.request.urlopen("https://is.gd/create.php?format=simple&url="
                                    + urllib.parse.quote(url, safe=""), timeout=5) as r:
            short = r.read().decode().strip()
    except (OSError, ValueError):
        return url
    if not re.fullmatch(r"https://is\.gd/\w+", short):
        return url
    known[url] = short
    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        SHORT_URLS.write_text(json.dumps(known, indent=1))
    except OSError:
        pass
    return short


def youtube_text(meta, start=0.0, end=None):
    """Title and description for YouTube. Mythic+: the bosses as chapters (YouTube makes
    chapters of the time stamps: the first at 0:00, at least three, 10 s apart)."""
    end = meta.get("duration", 0) if end is None else end
    result = YT_RESULT.get(meta.get("result"), "avbruten")
    wcl = meta.get("wcl") or {}
    if meta.get("result") == "wipe" and wcl.get("bossPercentage") is not None:
        result += f" på {round(wcl['bossPercentage'])} %"
    if meta.get("kind") == "mplus":
        title = f"+{meta.get('level')} {meta.get('name', '')} – {result}"
    elif meta.get("kind") == "cs2":
        title = f"CS2 {meta.get('name', '')} {meta.get('difficulty', '')} – {result}" + (
            f" {meta['score']}" if meta.get("score") else "")
    else:
        title = f"{meta.get('name', '')} {meta.get('difficulty', '')}".strip() + f" – {result}"
    title = re.sub(r"[<>]", "", title)[:100]

    when = datetime.fromtimestamp(meta.get("started", time.time()))
    line = [f"{when.day} {SV_MONTHS[when.month - 1]} {when.year}"]
    parts = (meta.get("player") or "").split("-")
    if len(parts) >= 3:
        line.append(f"{parts[0]} ({'-'.join(parts[1:-1])})")
    if meta.get("fight"):
        line.append(yt_clock(meta["fight"]))
    desc = [title, " · ".join(line), ""]
    if wcl.get("url"):
        # YouTube makes "#fight" a hashtag and cuts the link there – Warcraft Logs takes ?fight= too
        desc += [f"Warcraft Logs: {short_url(wcl['url'].replace('#', '?', 1))}", ""]

    if meta.get("kind") == "mplus":
        chapters, last = [(0, "Start")], 0
        key = meta.get("fightStart", 0) - start
        if key >= 10:
            chapters.append((key, "Nyckeln startar"))
        for m in sorted(meta.get("markers", []), key=lambda m: m["t"]):
            t = m["t"] - start
            if m.get("kind") == "boss" and 0 <= t <= end - start:
                chapters.append((t, m["text"]))
        kept = []
        for t, text in chapters:  # 10 s apart, else YouTube makes no chapters at all
            if not kept or t - kept[-1][0] >= 10:
                kept.append((t, text))
        if len(kept) >= 2:
            desc += [f"{yt_clock(t)} {text}" for t, text in kept] + [""]
    if meta.get("kind") == "cs2":  # the multikills with times (not chapters – too close together)
        best = [m for m in meta.get("markers", []) if m.get("kind") == "kill" and not m["text"].startswith("Kill")
                and start <= m["t"] <= end]
        if best:
            desc += [f"{yt_clock(m['t'] - start)} {m['text']}" for m in best] + [""]
    deaths = [m for m in meta.get("markers", []) if m.get("kind") == "death" and start <= m["t"] <= end]
    if deaths:
        desc += [f"Dödsfall: {len(deaths)}", ""]
    desc.append("Inspelad med GoblinRecorder på GOBLINCAKES")
    return {"title": title, "description": "\n".join(desc)}


YT_COPY_HOURS = 3   # the cut copies for YouTube Studio (folder/YouTube) go after this (5 Nov, the user:
                    # "efter uppladdningen är det ingen mening att ha den kvar") – the video itself stays


def prune_youtube_copies(folder):
    """The YouTube Studio copies older than YT_COPY_HOURS away. Only .mp4 directly in <folder>/YouTube.
    Returns how many."""
    d = Path(folder) / "YouTube"
    gone = 0
    try:
        for f in d.glob("*.mp4"):
            if time.time() - f.stat().st_mtime > YT_COPY_HOURS * 3600:
                f.unlink(missing_ok=True)
                gone += 1
    except OSError:
        pass
    return gone


def _probe_for_youtube(video):
    """(duration in seconds, number of audio tracks) – (0, 99) when ffprobe can't tell (= make a copy)."""
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration:stream=codec_type",
                        "-of", "json", str(video)], capture_output=True, text=True)
    try:
        d = json.loads(r.stdout)
        audio = sum(1 for x in d.get("streams", []) if x.get("codec_type") == "audio")
        return float(d["format"]["duration"]), audio
    except (ValueError, KeyError, TypeError):
        return 0.0, 99


def youtube_clip(video, start, end, dest):
    """The file for YouTube → (path, error text or ""). Nothing cut and at most one audio track: the
    video itself (5 Nov, the user: start and end are hardly ever cut – no copy, no wait, no space).
    Otherwise a copy cut without re-encoding (same quality), only the first audio track – YouTube plays
    just one. No "+faststart": that rewrote the whole file once more (6.2 GB: 75 s → 130–150 s) and is
    only for playing while downloading – YouTube takes the whole file and makes its own."""
    length, audio = _probe_for_youtube(video)
    if length and audio <= 1 and start <= 0.5 and (not end or end >= length - 0.5):
        return Path(video), ""
    dest.parent.mkdir(parents=True, exist_ok=True)
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y"]
    if start > 0:
        cmd += ["-ss", f"{start:.3f}"]
    cmd += ["-i", str(video)]
    if end:
        cmd += ["-t", f"{max(end - start, 1):.3f}"]
    cmd += ["-map", "0:v:0", "-map", "0:a:0?", "-c", "copy", str(dest)]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0 or not dest.is_file():
        return dest, (r.stderr or "ffmpeg misslyckades").strip().splitlines()[-1]
    return dest, ""


# ---------------------------------------------------------------- YouTube upload (API)

# Straight to your channel with YouTube Data API v3 (15 Oct, the user's wish – the browser way
# above stays). You make a Google Cloud project with an OAuth client of the type "Desktop
# app" once (like the Warcraft Logs client); signing in goes through the browser to a port on
# 127.0.0.1 (PKCE). Only the right to upload (youtube.upload) + your e-mail address to show
# who is signed in. Note: Google locks videos from an API project that hasn't been audited
# (projects made after 28 July 2020) as private – the YouTube API audit form lifts it.
YT_FILE = CONFIG_DIR / "youtube.json"  # client id/secret + refresh token, only readable by you
YT_CONSOLE = "https://console.cloud.google.com/apis/credentials"
YT_AUDIT = "https://support.google.com/youtube/contact/yt_api_form?hl=en"   # only in English – Swedish gave "inte support på ditt språk" (5 Nov)
YT_SCOPES = "https://www.googleapis.com/auth/youtube.upload openid email"
YT_CHUNK = 16 * 1024 * 1024  # bytes per request (a multiple of 256 KiB, as YouTube wants)


def yt_load():
    try:
        return json.loads(YT_FILE.read_text())
    except (OSError, ValueError):
        return {}


def yt_save(data):
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    tmp = YT_FILE.with_suffix(".tmp")
    tmp.touch(mode=0o600)
    os.chmod(tmp, 0o600)
    tmp.write_text(json.dumps(data, indent=1))
    tmp.replace(YT_FILE)


def yt_state():
    """{"client": the OAuth client is saved, "signedIn": a refresh token, "email": who}."""
    d = yt_load()
    return {"client": bool(d.get("clientId") and d.get("clientSecret")),
            "signedIn": bool(d.get("refreshToken")), "email": d.get("email", "")}


def yt_set_client(client_id, secret):
    client_id, secret = client_id.strip(), secret.strip()
    if not client_id.endswith(".apps.googleusercontent.com"):
        raise RuntimeError("Client ID ska sluta med .apps.googleusercontent.com")
    yt_save({"clientId": client_id, "clientSecret": secret})


def yt_forget(keep_client=True):
    d = yt_load()
    token = d.get("refreshToken")
    if token:  # also tell Google, so the access is gone from your account too
        import urllib.parse
        import urllib.request
        try:
            urllib.request.urlopen(urllib.request.Request(
                "https://oauth2.googleapis.com/revoke",
                data=urllib.parse.urlencode({"token": token}).encode()), timeout=10).close()
        except (OSError, urllib.error.URLError):
            pass
    if keep_client and d.get("clientId"):
        yt_save({"clientId": d["clientId"], "clientSecret": d.get("clientSecret", "")})
    else:
        try:
            YT_FILE.unlink()
        except OSError:
            pass


def _yt_token_request(fields):
    import urllib.parse
    import urllib.request
    req = urllib.request.Request("https://oauth2.googleapis.com/token",
                                 data=urllib.parse.urlencode(fields).encode(),
                                 headers={"Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        try:
            err = json.loads(e.read()).get("error", "")
        except ValueError:
            err = ""
        if err == "invalid_grant":
            raise RuntimeError("Inloggningen har gått ut – logga in på YouTube igen "
                               "(Google gör så efter 7 dagar när projektet står på Testing)") from e
        if err == "invalid_client":
            raise RuntimeError("Fel Client ID eller hemlighet") from e
        raise RuntimeError(f"Google svarade {e.code} {err}".strip()) from e


def yt_login(open_url, timeout=300):
    """Sign in through the browser: Google sends you back to a port on 127.0.0.1 with a code,
    which becomes a refresh token. open_url(url) opens the browser. Returns the e-mail."""
    import http.server
    import threading
    import urllib.parse
    d = yt_load()
    if not d.get("clientId"):
        raise RuntimeError("Ingen OAuth-klient inlagd")
    verifier = secrets.token_urlsafe(64)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).decode().rstrip("=")
    state = secrets.token_urlsafe(16)
    got = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            if q.get("state", [""])[0] != state:
                self.send_response(404)
                self.end_headers()
                return
            got["code"] = q.get("code", [""])[0]
            got["error"] = q.get("error", [""])[0]
            ok = bool(got["code"])
            page = ("<h2>Klart – du kan stänga fliken och gå tillbaka till GoblinRecorder.</h2>" if ok
                    else "<h2>Inloggningen avbröts.</h2>")
            body = ("<!doctype html><meta charset=utf-8><title>GoblinRecorder</title>"
                    "<body style='background:#0E1420;color:#E6ECF5;font-family:sans-serif;padding:40px'>"
                    + page).encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
    redirect = f"http://127.0.0.1:{server.server_port}"
    url = "https://accounts.google.com/o/oauth2/v2/auth?" + urllib.parse.urlencode({
        "client_id": d["clientId"], "redirect_uri": redirect, "response_type": "code",
        "scope": YT_SCOPES, "code_challenge": challenge, "code_challenge_method": "S256",
        "state": state, "access_type": "offline", "prompt": "consent"})
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        open_url(url)
        end = time.time() + timeout
        while "code" not in got and time.time() < end:
            time.sleep(0.2)
    finally:
        server.shutdown()
        server.server_close()
    if not got.get("code"):
        raise RuntimeError("Inloggningen avbröts" if got.get("error") or "code" in got
                           else "Ingen inloggning inom 5 minuter")
    tok = _yt_token_request({"client_id": d["clientId"], "client_secret": d.get("clientSecret", ""),
                             "code": got["code"], "code_verifier": verifier,
                             "grant_type": "authorization_code", "redirect_uri": redirect})
    if not tok.get("refresh_token"):
        raise RuntimeError("Google gav ingen inloggning som håller – försök igen")
    email = ""
    try:  # the id token's middle part says who signed in (straight from Google, over https)
        part = tok.get("id_token", "").split(".")[1]
        email = json.loads(base64.urlsafe_b64decode(part + "=" * (-len(part) % 4))).get("email", "")
    except (IndexError, ValueError):
        pass
    d.update({"refreshToken": tok["refresh_token"], "accessToken": tok.get("access_token", ""),
              "expires": time.time() + tok.get("expires_in", 3600) - 60, "email": email})
    yt_save(d)
    return email


def _yt_access():
    d = yt_load()
    if not d.get("refreshToken"):
        raise RuntimeError("Inte inloggad på YouTube")
    if d.get("accessToken") and time.time() < d.get("expires", 0):
        return d["accessToken"]
    tok = _yt_token_request({"client_id": d["clientId"], "client_secret": d.get("clientSecret", ""),
                             "refresh_token": d["refreshToken"], "grant_type": "refresh_token"})
    d.update({"accessToken": tok["access_token"], "expires": time.time() + tok.get("expires_in", 3600) - 60})
    yt_save(d)
    return d["accessToken"]


YT_ERRORS = {
    "quotaExceeded": "YouTubes dagliga gräns för API-projektet är nådd – försök igen i morgon",
    "uploadLimitExceeded": "Kanalen har laddat upp så många filmer som YouTube tillåter i dag",
    "youtubeSignupRequired": "Google-kontot har ingen YouTube-kanal än – skapa en på youtube.com först",
    "forbidden": "YouTube nekade uppladdningen – är YouTube Data API v3 påslaget i projektet?",
    "accessNotConfigured": "YouTube Data API v3 är inte påslaget i Google Cloud-projektet",
    "insufficientPermissions": "Inloggningen saknar rätt att ladda upp – logga in igen",
    "invalidTitle": "YouTube godtog inte titeln",
    "invalidDescription": "YouTube godtog inte beskrivningen",
}


def _yt_error(status, body):
    try:
        err = json.loads(body).get("error", {})
        reasons = [e.get("reason", "") for e in err.get("errors", [])]
        for r in reasons:
            if r in YT_ERRORS:
                return YT_ERRORS[r]
        if any("SERVICE_DISABLED" in json.dumps(d) for d in err.get("details", [])):
            return YT_ERRORS["accessNotConfigured"]
        return f"YouTube svarade {status}: {err.get('message', '')}".strip()
    except (ValueError, AttributeError):
        return f"YouTube svarade {status}"


def _yt_request(method, url, body=None, headers=None):
    import http.client
    import urllib.parse
    u = urllib.parse.urlsplit(url)
    conn = http.client.HTTPSConnection(u.netloc, timeout=120)
    try:
        conn.request(method, u.path + ("?" + u.query if u.query else ""), body=body, headers=headers or {})
        r = conn.getresponse()
        return r.status, {k.lower(): v for k, v in r.getheaders()}, r.read()
    finally:
        conn.close()


def yt_upload(path, title, description, privacy="private", progress=None, cancelled=None):
    """Resumable upload (several tries per piece, continues where it stopped). progress(sent,
    total) after each piece; cancelled() → True stops. Returns the video's id."""
    total = os.path.getsize(path)
    meta = {"snippet": {"title": title[:100], "description": description[:5000], "categoryId": "20"},
            "status": {"privacyStatus": privacy, "selfDeclaredMadeForKids": False}}
    status, head, body = _yt_request(
        "POST", "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status",
        json.dumps(meta).encode(), {"Authorization": "Bearer " + _yt_access(),
                                    "Content-Type": "application/json; charset=UTF-8",
                                    "X-Upload-Content-Length": str(total),
                                    "X-Upload-Content-Type": "video/mp4"})
    if status != 200 or "location" not in head:
        raise RuntimeError(_yt_error(status, body))
    session = head["location"]
    sent, tries = 0, 0
    with open(path, "rb") as f:
        while True:
            if cancelled and cancelled():
                try:
                    _yt_request("DELETE", session, headers={"Authorization": "Bearer " + _yt_access()})
                except OSError:
                    pass
                raise RuntimeError("Avbruten")
            f.seek(sent)
            chunk = f.read(YT_CHUNK)
            hdr = {"Authorization": "Bearer " + _yt_access(), "Content-Length": str(len(chunk)),
                   "Content-Range": f"bytes {sent}-{sent + len(chunk) - 1}/{total}" if chunk else f"bytes */{total}"}
            try:
                status, head, body = _yt_request("PUT", session, chunk, hdr)
            except OSError:
                status, head, body = 0, {}, b""
            if status in (200, 201):
                if progress:
                    progress(total, total)
                return json.loads(body)["id"]
            if status == 308:  # this much has arrived – go on from there
                rng = head.get("range", "")
                sent = int(rng.rsplit("-", 1)[1]) + 1 if rng else 0
                tries = 0
                if progress:
                    progress(sent, total)
                continue
            if status in (400, 401, 403, 404):
                raise RuntimeError(_yt_error(status, body))
            tries += 1  # 5xx or the connection broke: ask how much arrived, then go on
            if tries > 8:
                raise RuntimeError(_yt_error(status, body) if status else "Uppladdningen avbröts – nätverket?")
            time.sleep(min(60, 2 ** tries))
            try:
                status, head, body = _yt_request("PUT", session, b"", {
                    "Authorization": "Bearer " + _yt_access(), "Content-Length": "0",
                    "Content-Range": f"bytes */{total}"})
                if status in (200, 201):
                    if progress:
                        progress(total, total)
                    return json.loads(body)["id"]
                if status == 308:
                    rng = head.get("range", "")
                    sent = int(rng.rsplit("-", 1)[1]) + 1 if rng else 0
            except OSError:
                pass


def make_thumb(video, at, dest):
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-ss", str(at),
                    "-i", str(video), "-frames:v", "1", "-vf", "scale=480:-2", str(dest)],
                   capture_output=True)


def remove_video(path):
    p = Path(path)
    for f in (p, p.with_suffix(".json"), p.with_suffix(".jpg")):
        try:
            f.unlink()
        except OSError:
            pass


KEPT_RESULTS = ("kill", "timed", "win", "done")  # a raid kill, a key in time, an arena won / a Solo Shuffle
# CS2 matches always stay (a lost match can have your ace); the oldest go above the folder's limit
RAID_WIPES_KEPT = 2  # per boss and difficulty while you raid – the newest ones


def drop_old_wipes(folder, video):
    """After a raid wipe is saved: keep only the newest wipes of that boss and difficulty."""
    if video.get("kind") != "raid" or video.get("result") == "kill":
        return []
    same = [v for v in video_files(folder) if v.get("kind") == "raid" and v.get("result") != "kill"
            and v.get("name") == video.get("name") and v.get("difficulty") == video.get("difficulty")
            and not v.get("keep")]
    gone = sorted(same, key=lambda v: v.get("started", 0), reverse=True)[RAID_WIPES_KEPT:]
    for v in gone:
        remove_video(v["path"])
    return [v["file"] for v in gone]


def drop_old_tests(folder, video):
    """Only the newest test recording stays (unless kept); a test also goes when WoW closes."""
    gone = [v for v in video_files(folder) if v.get("kind") == "test" and v["path"] != str(video)
            and not v.get("keep")]
    for v in gone:
        remove_video(v["path"])
    return [v["file"] for v in gone]


def drop_non_kills(folder):
    """When WoW closes: everything that is not a kill (or a key in time) goes, unless kept."""
    gone = [v for v in video_files(folder) if v.get("result") not in KEPT_RESULTS and not v.get("keep")
            and v.get("kind") not in ("cs2", "cs2clip")]
    for v in gone:
        remove_video(v["path"])
    return [v["file"] for v in gone]


def prune(folder, max_gb):
    """Oldest videos go when the folder is over max_gb (not the ones marked keep)."""
    vids = video_files(folder)
    total = sum(v["size"] for v in vids)
    limit = max_gb * 1024 ** 3
    for v in reversed(vids):
        if total <= limit:
            break
        if v.get("keep") or not v["size"]:
            continue
        if v.get("kind") == "cs2" and v.get("clipsMade"):  # the clips stay, the match's card too
            Path(v["path"]).unlink(missing_ok=True)
            set_meta(v["path"], videoRemoved=True)
        else:
            remove_video(v["path"])
        total -= v["size"]


# ---------------------------------------------------------------- Warcraft Logs

# Which Warcraft Logs fight a video shows. Nothing is uploaded from here – Warcraft Logs'
# own uploader (Archon) does that; we only look the fight up with the public API. Needs an
# API client (id + secret) you make once on warcraftlogs.com; reports must be public.
WCL = "https://www.warcraftlogs.com"
WCL_FILE = CONFIG_DIR / "wcl.json"  # client id/secret + token, only readable by you
WCL_CLIENTS_PAGE = f"{WCL}/api/clients/"


def wcl_load():
    try:
        return json.loads(WCL_FILE.read_text())
    except (OSError, ValueError):
        return {}


def wcl_save(data):
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    tmp = WCL_FILE.with_suffix(".tmp")
    tmp.touch(mode=0o600)
    os.chmod(tmp, 0o600)
    tmp.write_text(json.dumps(data, indent=1))
    tmp.replace(WCL_FILE)


def wcl_configured():
    d = wcl_load()
    return bool(d.get("clientId") and d.get("clientSecret"))


def _wcl_token(data=None, force=False):
    import urllib.parse
    import urllib.request
    data = data or wcl_load()
    if not data.get("clientId") or not data.get("clientSecret"):
        raise RuntimeError("Ingen Warcraft Logs-klient inlagd")
    if not force and data.get("accessToken") and time.time() < data.get("expires", 0):
        return data["accessToken"]
    auth = base64.b64encode(f"{data['clientId']}:{data['clientSecret']}".encode()).decode()
    req = urllib.request.Request(f"{WCL}/oauth/token", data=urllib.parse.urlencode(
        {"grant_type": "client_credentials"}).encode(), headers={
        "Authorization": "Basic " + auth, "Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            tok = json.loads(r.read())
    except urllib.error.HTTPError as e:
        raise RuntimeError("Fel id eller hemlighet" if e.code in (400, 401) else f"Warcraft Logs svarade {e.code}") from e
    data.update({"accessToken": tok["access_token"], "expires": time.time() + tok.get("expires_in", 3600) - 60})
    wcl_save(data)
    return data["accessToken"]


def wcl_set_client(client_id, secret):
    """Save and test the API client. Raises with a readable text when it does not work."""
    data = {"clientId": client_id.strip(), "clientSecret": secret.strip()}
    _wcl_token(data, force=True)


def wcl_forget():
    try:
        WCL_FILE.unlink()
    except OSError:
        pass


# 18 Nov (the user: "something drew on my WCL quota while I played"): the service asked every 15 s for
# short wipes that never come to Warcraft Logs, and went on asking with the hour's points spent (429 every
# 15 s). Now: nothing is fetched while you play – only when you look (GoblinRecorder's window, the dashboard,
# Kakan: wcl_ask) and once after the raid; with the points spent every program waits (WCL_PAUSE).
WCL_ASK = CACHE_DIR / "wcl-ask"  # a window that shows Warcraft Logs data asks the service for a round
WCL_DONE = CACHE_DIR / "wcl-fetched"  # … the service touches this when the round is done
WCL_PAUSE = CACHE_DIR / "wcl-pause"  # the hour's points spent: no calls before this time (shared by all)
WCL_PAUSE_FOR = 15 * 60  # when Warcraft Logs does not say for how long
_wcl_asked = 0.0


class WclQuotaSpent(RuntimeError):
    pass


def wcl_paused():
    """When the hour's points come back (time.time()), or 0."""
    try:
        until = float(WCL_PAUSE.read_text())
    except (OSError, ValueError):
        return 0
    return until if until > time.time() else 0


def _wcl_pause(seconds=None):
    until = time.time() + (seconds or WCL_PAUSE_FOR)
    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        WCL_PAUSE.write_text(str(until))
    except OSError:
        pass
    return until


def _quota_text(until):
    return f"timkvoten på Warcraft Logs är slut – den kommer tillbaka ungefär {time.strftime('%H:%M', time.localtime(until))}"


def wcl_ask(every=0):
    """Ask GoblinRecorder's service to fetch the videos' links and numbers now (it does not while you play).
    every: not again from this program within that many seconds (a window that stays open)."""
    global _wcl_asked
    if every and time.time() - _wcl_asked < every:
        return False
    _wcl_asked = time.time()
    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        WCL_ASK.touch()
    except OSError:
        return False
    return True


def wcl_ask_wait(timeout=45):
    """wcl_ask + wait for the service's round (Kakan, before she reads the history). The service takes the ask
    within a few seconds; if it does not (not running), no waiting."""
    t0 = time.time()
    if not wcl_ask():
        return False
    while time.time() - t0 < timeout:
        time.sleep(0.5)
        try:
            if WCL_DONE.stat().st_mtime >= t0:
                return True
        except OSError:
            pass
        if WCL_ASK.exists() and time.time() - t0 > 8:
            return False
    return False


def wcl_query(query, variables=None):
    import urllib.error
    import urllib.request
    if until := wcl_paused():
        raise WclQuotaSpent(_quota_text(until))
    req = urllib.request.Request(f"{WCL}/api/v2/client", data=json.dumps(
        {"query": query, "variables": variables or {}}).encode(), headers={
        "Authorization": "Bearer " + _wcl_token(), "Content-Type": "application/json",
        "Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            out = json.loads(r.read())
    except urllib.error.HTTPError as e:
        if e.code == 429:
            try:
                wait = int(e.headers.get("Retry-After") or 0)
            except ValueError:
                wait = 0
            raise WclQuotaSpent(_quota_text(_wcl_pause(wait))) from e
        raise
    errors = out.get("errors") or []
    # 22 Oct: with the hour's 1000 points spent the answer has data, but the asked parts are null
    if any("points remaining" in (e.get("message") or "") for e in errors):
        raise WclQuotaSpent(_quota_text(_wcl_pause()))
    if errors and not out.get("data"):
        raise RuntimeError(errors[0].get("message", "fel från Warcraft Logs"))
    return out["data"]


def server_slug(realm):
    """Realm in the combat log ("TwistingNether", "Al'Akir") → Warcraft Logs' slug."""
    realm = re.sub(r"(?<=[a-z])(?=[A-Z])", "-", realm).replace("'", "")
    return re.sub(r"[^a-z0-9-]", "", realm.lower().replace(" ", "-"))


REPORT_FIELDS = ("code startTime endTime zone { id name expansion { id name } } fights { id encounterID name kill startTime endTime "
                 "bossPercentage fightPercentage keystoneLevel difficulty averageItemLevel }")


def wcl_reports(player, start_ms, end_ms):
    """Public reports around a time that the recording character is in: its recent
    reports, your own uploads and its guild's (Name-Realm-Region from the combat log).
    12 Oct: the character's list only gets a report a while after the upload (tonight's key
    was missing an hour later), your account's list has it at once."""
    parts = player.split("-")
    if len(parts) < 3:
        return []
    name, region, realm = parts[0], parts[-1], "-".join(parts[1:-1])
    window = {"from": start_ms - 8 * 3600 * 1000, "to": end_ms + 8 * 3600 * 1000}
    data = wcl_query(
        "query($n:String,$s:String,$r:String){ characterData { character(name:$n, serverSlug:$s,"
        " serverRegion:$r) { guilds { id } recentReports(limit: 10) { data { owner { id name } "
        + REPORT_FIELDS + " } } } } }",
        {"n": name, "s": server_slug(realm), "r": region.lower()})
    char = data["characterData"]["character"] or {}
    recent = (char.get("recentReports") or {}).get("data") or []
    reports = [r for r in recent if r["startTime"] <= end_ms and r["endTime"] >= start_ms]
    user = wcl_user(player, recent)
    if user:
        reports += wcl_query(
            "query($u:Int,$from:Float,$to:Float){ reportData { reports(userID:$u, startTime:$from,"
            " endTime:$to, limit: 10) { data { " + REPORT_FIELDS + " } } } }",
            dict(window, u=user))["reportData"]["reports"]["data"]
    for g in char.get("guilds") or []:
        reports += wcl_query(
            "query($g:Int,$from:Float,$to:Float){ reportData { reports(guildID:$g, startTime:$from,"
            " endTime:$to, limit: 10) { data { " + REPORT_FIELDS + " } } } }",  # more is too costly for the API
            dict(window, g=g["id"])
        )["reportData"]["reports"]["data"]
    return reports


def wcl_user(player, recent):
    """Your Warcraft Logs account (its id): the uploader of the character's earlier reports
    whose name is the character's name – Archon uploads under your account. Kept in wcl.json
    once found."""
    data = wcl_load()
    users = data.get("users") or {}
    if users.get(player):
        return users[player]
    name = player.split("-")[0].lower()
    for r in recent:
        owner = r.get("owner") or {}
        if owner.get("id") and str(owner.get("name", "")).lower() == name:
            users[player] = owner["id"]
            data["users"] = users
            wcl_save(data)
            return owner["id"]
    return None


ROLE_ORDER = {"tanks": 0, "healers": 1, "dps": 2}


def wcl_stats(wcl):
    """Everyone in the fight: class, spec, role, DPS, HPS, parse and item level parse (against
    the same item level; healers by HPS, the others by DPS; only kills and timed keys have
    parses) and deaths – the same numbers as the
    report page (total / the fight's time)."""
    rep = wcl_query(
        "query($c:String,$f:[Int]){ reportData { report(code:$c) {"
        " details: playerDetails(fightIDs:$f) dmg: table(dataType: DamageDone, fightIDs:$f)"
        " heal: table(dataType: Healing, fightIDs:$f) deaths: table(dataType: Deaths, fightIDs:$f)"
        " rdps: rankings(fightIDs:$f, playerMetric: dps) rhps: rankings(fightIDs:$f, playerMetric: hps) } } }",
        {"c": wcl["code"], "f": [int(wcl["fight"])]})["reportData"]["report"]

    def data(key):
        v = rep.get(key) or {}
        return v.get("data") if isinstance(v, dict) else None

    def per_second(table):
        t = data(table) or {}
        secs = max((t.get("totalTime") or 0) / 1000, 1)
        return {e["name"]: e.get("total", 0) / secs for e in t.get("entries") or []}

    def parses(table):
        return {name: row for (_, name), row in rank_rows(data(table)).items()}

    dps, hps = per_second("dmg"), per_second("heal")
    pdps, phps = parses("rdps"), parses("rhps")
    estimate = False
    if not (pdps or phps) and (data("rdps") or data("rhps")):
        # not ranked yet: against all parses instead, what the report page shows meanwhile (61 % on
        # a +15 the rankings still had at 0 – 22 Oct); still unranked, so it is asked again
        est = wcl_query(
            "query($c:String,$f:[Int]){ reportData { report(code:$c) {"
            " rdps: rankings(fightIDs:$f, playerMetric: dps, compare: Parses)"
            " rhps: rankings(fightIDs:$f, playerMetric: hps, compare: Parses) } } }",
            {"c": wcl["code"], "f": [int(wcl["fight"])]})["reportData"]["report"]
        rep.update(est)
        pdps, phps = parses("rdps"), parses("rhps")
        estimate = bool(pdps or phps)
    deaths = {}
    for e in (data("deaths") or {}).get("entries") or []:
        deaths[e["name"]] = deaths.get(e["name"], 0) + 1
    players = []
    for role, people in ((data("details") or {}).get("playerDetails") or {}).items():
        for p in people:
            name = p["name"]
            parse, ilvl_parse, rank, of = (phps if role == "healers" else pdps).get(name, (None,) * 4)
            players.append({
                "name": name, "class": p.get("type", ""), "role": role,
                "spec": (p.get("specs") or [{}])[0].get("spec", ""),
                "dps": round(dps.get(name, 0)), "hps": round(hps.get(name, 0)),
                "parse": parse, "ilvlParse": ilvl_parse, "rank": rank, "rankOf": of, "ilvl": p.get("maxItemLevel") or p.get("minItemLevel"),
                "deaths": deaths.get(name, 0)})
    players.sort(key=lambda p: (ROLE_ORDER.get(p["role"], 3), -p["dps"]))
    return {"players": players, "deaths": sum(deaths.values()), "fetched": time.time(),
            "ranked": bool(pdps or phps) and not estimate, "estimate": estimate, "keyLevel": True}


MPLUS_DIFFICULTY = 10  # Warcraft Logs' difficulty for Mythic+ in rankings


def rank_rows(fights):
    """A rankings answer → {(fightID, name): (parse, ilvl parse, rank, of)} – the parse Warcraft Logs' report page
    shows."""
    out = {}
    for fight in fights or []:
        for role in (fight.get("roles") or {}).values():
            for c in role.get("characters") or []:
                # rank = totalParses with 0 %: a key Warcraft Logs hasn't ranked yet (no team/affixes in the
                # rankings either – 22 Oct); "~N" alone is its usual estimate with a real percent
                if c.get("rankPercent") is not None and str(c.get("rank", "")).lstrip("~") != str(c.get("totalParses")):
                    key = (fight.get("fightID"), c["name"])
                    if fight.get("difficulty") == MPLUS_DIFFICULTY:
                        # M+: the report page's parse is against the same key level (bracket) – 64 against
                        # all levels was 0 at +13 on the page (29 Oct); the other number = all levels
                        out[key] = (c.get("bracketPercent"), c["rankPercent"], None, None)
                    else:
                        out[key] = (c["rankPercent"], c.get("bracketPercent"), c.get("rank"), c.get("totalParses"))
    return out


# The parses again for a week (2 Nov, the user: yesterday's didn't match Warcraft Logs): a percent moves the first
# days as more logs come in, and one fetched too early can be plain wrong – 100 against 32 at the same item level
# on Entombed Sentinels, 6 when asked again. Once a day; an odd one (far above its item level parse) hourly.
PARSE_REFRESH_DAYS = 7
PARSE_REFRESH_EVERY = 24 * 3600
PARSE_ODD = 30  # parse this much above the item level parse = not settled


def wow_parses_refresh(folder=None, now=None, reports=10):
    """Your kills and timed keys from the last week in WoW Stats: their parses fetched again from Warcraft Logs
    (one call per report and metric) – the history and the videos' cards. Returns how many changed."""
    now = now or time.time()
    hist = wow_history()
    due = {}  # report code → {history key: fight}
    for key, e in hist.items():
        if not isinstance(e, dict) or e.get("result") not in ("kill", "timed") or "#fight=" not in (e.get("url") or ""):
            continue
        if now - (e.get("started") or 0) > PARSE_REFRESH_DAYS * 86400:
            continue
        odd = e.get("parse") is not None and e.get("ilvlParse") is not None and e["parse"] - e["ilvlParse"] >= PARSE_ODD
        if now - e.get("parsesChecked", 0) < (3600 if odd else PARSE_REFRESH_EVERY):
            continue
        code = e["url"].split("/reports/")[1].split("#")[0]
        due.setdefault(code, {})[key] = int(e["url"].split("#fight=")[1])
    changed = {}
    for code, keys in list(due.items())[:reports]:
        rep = wcl_query("query($c:String,$f:[Int]){ reportData { report(code:$c) {"
                        " rdps: rankings(fightIDs:$f, playerMetric: dps) rhps: rankings(fightIDs:$f, playerMetric: hps) } } }",
                        {"c": code, "f": sorted(set(keys.values()))})["reportData"]["report"]
        rows = {m: rank_rows(((rep.get(m) or {}).get("data")) if isinstance(rep.get(m), dict) else None)
                for m in ("rdps", "rhps")}
        for key, fight in keys.items():
            e = hist[key]
            row = rows["rhps" if e.get("role") == "healers" else "rdps"].get((fight, e["player"].split("-")[0]))
            e["parsesChecked"] = now
            if row and (row[0], row[1]) != (e.get("parse"), e.get("ilvlParse")):
                e["parse"], e["ilvlParse"] = row[0], row[1]
                changed[key] = e
    if due:
        _save_history(hist)
    for v in video_files(folder) if folder and changed else []:
        e = changed.get(f"{v.get('player')}|{int(v.get('started', 0))}")
        st = v.get("wclStats")
        if not e or not st:
            continue
        for p in st.get("players", []):
            if p.get("name") == e["player"].split("-")[0]:
                p["parse"], p["ilvlParse"] = e["parse"], e["ilvlParse"]
        set_meta(v["path"], wclStats=st)
    return len(changed)


def mplus_key_level_fix(folder):
    """At each service start: keys fetched the old way (before 29 Oct, or by an older service until the
    image has this) have the parse against all key levels and the key level's in the second column –
    turned round so they show what Warcraft Logs shows (videos' .json and the history). Fixed and new
    ones are marked keyLevel, so nothing is turned twice."""
    for path in Path(folder).glob("*.json"):
        try:
            meta = json.loads(path.read_text())
        except (OSError, ValueError):
            continue
        st = meta.get("wclStats")
        if meta.get("kind") != "mplus" or not st or st.get("keyLevel"):
            continue
        for p in st.get("players", []):
            p["parse"], p["ilvlParse"], p["rank"], p["rankOf"] = p.get("ilvlParse"), p.get("parse"), None, None
        st["keyLevel"] = True
        set_meta(path, wclStats=st)
    hist, changed = wow_history(), False
    for e in hist.values():
        if isinstance(e, dict) and e.get("kind") == "mplus" and e.get("parse") is not None and not e.get("keyLevel"):
            e["parse"], e["ilvlParse"], e["keyLevel"] = e.get("ilvlParse"), e.get("parse"), True
            changed = True
    if changed:
        _save_history(hist)


def wcl_ilvl(wcl, player=""):
    """The group's average item level in the fight ("avg.ilvl" on the card – Warcraft Logs' own
    figure for the fight) and your own – about 3 of the hour's 1000 points (22 Oct, the user's wish)."""
    rep = wcl_query("query($c:String,$f:[Int]){ reportData { report(code:$c) { fights(fightIDs:$f) { averageItemLevel }"
                    " details: playerDetails(fightIDs:$f) } } }",
                    {"c": wcl["code"], "f": [int(wcl["fight"])]})["reportData"]["report"]
    people = [p for ps in ((((rep.get("details") or {}).get("data")) or {}).get("playerDetails") or {}).values() for p in ps]
    mine = next((p for p in people if player and p["name"] == player.split("-")[0]), {})
    avg = ((rep.get("fights") or [{}])[0] or {}).get("averageItemLevel")
    return {"avgIlvl": round(avg, 2) if avg else None, "ilvl": mine.get("maxItemLevel") or mine.get("minItemLevel")}


def wcl_find(meta, reports=None):
    """The Warcraft Logs fight a video shows, or None (not uploaded yet / not public). reports: already
    fetched (wcl_find_all: one search for all the evening's videos)."""
    start_ms = meta["started"] * 1000
    end_ms = start_ms + max(meta.get("fight", 0), 1) * 1000
    best, best_score = None, None
    if reports is None:
        reports = wcl_reports(meta.get("player", ""), start_ms, end_ms)
    for rep in reports:
        for f in rep.get("fights") or []:
            fs, fe = rep["startTime"] + f["startTime"], rep["startTime"] + f["endTime"]
            if meta["kind"] == "raid":
                if str(f["encounterID"]) != str(meta.get("encounterId")) or abs(fs - start_ms) > 20000:
                    continue
                score = abs(fs - start_ms)
            else:
                overlap = min(fe, end_ms) - max(fs, start_ms)
                if not f.get("keystoneLevel") or overlap <= 0:
                    continue
                score = -overlap
            if f.get("keystoneLevel"):  # its report's zone tells the season ("Mythic+ Season 2")
                wow_season_seen(rep.get("zone"), rep["startTime"], meta.get("player", "").split("-")[-1])
            if best_score is None or score < best_score:
                best_score = score
                best = {"code": rep["code"], "fight": f["id"], "kill": f.get("kill"),
                        "bossPercentage": f.get("bossPercentage"), "avgIlvl": f.get("averageItemLevel"),
                        "url": f"{WCL}/reports/{rep['code']}#fight={f['id']}"}
    return best


def wcl_not_coming(meta, reports):
    """True when the video's fight will never be on Warcraft Logs: a report covers its time and has fights
    after it, but not this one (18 Nov: wipes of 1–13 s are not kept by Warcraft Logs – they were looked for
    every 15 s for a day)."""
    start_ms = meta["started"] * 1000
    end_ms = start_ms + max(meta.get("fight", 0), 1) * 1000
    for rep in reports:
        fights = rep.get("fights") or []
        if rep["startTime"] <= start_ms and any(rep["startTime"] + f["startTime"] > end_ms + 30000 for f in fights):
            return True
    return False


def wcl_find_all(videos):
    """The fights of many videos with one search per character (3 calls in all, not 3 per video).
    Returns {video path: link or None} and marks the videos whose fight will never come (wclMissing)."""
    out = {}
    by_player = {}
    for v in videos:
        by_player.setdefault(v.get("player", ""), []).append(v)
    for player, vs in by_player.items():
        start_ms = min(v["started"] for v in vs) * 1000
        end_ms = max(v["started"] + max(v.get("fight", 0), 1) for v in vs) * 1000
        reports = wcl_reports(player, start_ms, end_ms)
        for v in vs:
            out[v["path"]] = found = wcl_find(v, reports)
            if not found and wcl_not_coming(v, reports):
                set_meta(v["path"], wclMissing=time.time())
    return out

# ---------------------------------------------------------------- WoW Stats / CS2 Stats
# (22 Oct, the user's wish: two buttons at the top of the window, and – the user's decision – put
# together from what is already fetched, not from more Warcraft Logs/Raider.io calls.) Every
# recorded pull and key goes into your own history when it is saved; its Warcraft Logs numbers
# (your parse, DPS/HPS, item level) are added when the log is fetched. The history stays when the
# video goes (wipes and old videos are pruned), so WoW Stats keeps everything you recorded.
WOW_HISTORY = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share")) / "goblincakes" / "wow-history.json"
DIFF_ORDER = ["Mythic", "Heroic", "Normal", "LFR"]


def wow_history():
    try:
        return json.loads(WOW_HISTORY.read_text())
    except (OSError, ValueError):
        return {}


def wow_history_add(meta, stats=None):
    """A recorded pull/key into the history (kind raid or mplus), with your own row of the log's
    numbers when they are there."""
    if meta.get("kind") not in ("raid", "mplus") or not meta.get("player"):
        return
    hist = wow_history()
    key = f"{meta['player']}|{int(meta.get('started', 0))}"
    if key not in hist:  # the same pull already came from the log: this one takes its place
        twin = _same_pull(hist, meta)
        if twin:
            hist[key] = hist.pop(twin)
    e = dict(hist.get(key) or {})  # a copy: compared with the saved one below
    e.update({k: meta.get(k) for k in ("player", "kind", "name", "difficulty", "level", "result", "started",
                                       "fight", "encounterId", "avgIlvl")})
    if meta.get("ilvl"):
        e["ilvl"] = meta["ilvl"]
    if meta.get("wcl"):
        e["url"] = meta["wcl"].get("url")
    stats = stats or meta.get("wclStats")
    me = meta["player"].split("-")[0]
    row = next((p for p in (stats or {}).get("players", []) if p.get("name") == me), None)
    if row:
        e.update({k: row.get(k) for k in ("class", "spec", "role", "dps", "hps", "parse", "ilvlParse", "deaths")})
        if meta.get("kind") == "mplus" and stats.get("keyLevel"):
            e["keyLevel"] = True
        e["ilvl"] = row.get("ilvl") or e.get("ilvl")
    if hist.get(key) == e:
        return
    hist[key] = e
    _save_history(hist)


WCL_DIFFICULTIES = {1: "LFR", 3: "Normal", 4: "Heroic", 5: "Mythic"}  # Warcraft Logs' numbers
SAME_PULL = 60  # a recorded pull and a fight in the log this close (seconds, same boss) are the same


def _same_pull(hist, e):
    for k, o in hist.items():
        if (o.get("player") == e.get("player") and str(o.get("encounterId")) == str(e.get("encounterId"))
                and o.get("kind") == "raid" and abs((o.get("started") or 0) - (e.get("started") or 0)) < SAME_PULL):
            return k
    return None


def _save_history(hist):
    WOW_HISTORY.parent.mkdir(parents=True, exist_ok=True)
    tmp = WOW_HISTORY.with_suffix(".tmp")
    tmp.write_text(json.dumps(hist, ensure_ascii=False))
    tmp.replace(WOW_HISTORY)


def wcl_report_pulls(code, player):
    """Every boss pull in a Warcraft Logs report that you were in – wipes too, also ones that were
    not recorded or whose video is gone (22 Oct, the user: "the log is collected anyway") – into the
    history. A pull that is recorded too counts once. About 3 of the hour's 1000 points. Returns
    how many were new."""
    name = player.split("-")[0]
    r = wcl_query("query($c:String){ reportData { report(code:$c) { startTime fights(killType: Encounters) {"
                  " id encounterID name kill startTime endTime difficulty friendlyPlayers }"
                  " masterData { actors(type: \"Player\") { id name } } } } }", {"c": code})["reportData"]["report"]
    if not r:
        return 0
    ids = {a["id"] for a in (r.get("masterData") or {}).get("actors") or [] if a.get("name") == name}
    hist, new = wow_history(), 0
    for f in r.get("fights") or []:
        if f.get("difficulty") not in WCL_DIFFICULTIES or not ids & set(f.get("friendlyPlayers") or []):
            continue
        e = {"player": player, "kind": "raid", "name": f["name"], "difficulty": WCL_DIFFICULTIES[f["difficulty"]],
             "result": "kill" if f.get("kill") else "wipe", "started": (r["startTime"] + f["startTime"]) / 1000,
             "fight": (f["endTime"] - f["startTime"]) / 1000, "encounterId": str(f["encounterID"]),
             "url": f"{WCL}/reports/{code}#fight={f['id']}", "fromLog": True}
        twin = _same_pull(hist, e)
        if twin:
            if not hist[twin].get("url"):
                hist[twin]["url"] = e["url"]
            continue
        hist[f"{player}|log|{code}|{f['id']}"] = e
        new += 1
    _save_history(hist)
    return new


MISSING_DAYS = 7      # LETA EFTER SAKNADE looks this far back
MISSING_KEY_SAME = 300  # a key in the history this close (seconds, same dungeon) is the same run


def _evening(t):
    """The raid evening a time belongs to (a raid past midnight counts to the day it began)."""
    return time.strftime("%Y-%m-%d", time.localtime(t - 6 * 3600))


def wow_missing(days=MISSING_DAYS):
    """LETA EFTER SAKNADE in WoW Stats (8 Nov, the user's wish – Murder Row was uploaded by Archon but
    not recorded): your account's uploaded reports from the last week, against the history. Keys:
    every one that is missing. Raid: kills, and per boss, difficulty and report only the wipe that got
    the boss lowest – and that only when no wipe of that boss is there already (the user's choice).
    Only your own characters (the ones in the history). One Warcraft Logs call per account.
    Returns [{id, code, fight, player, kind, name, …}], newest first."""
    hist = wow_history()
    mine = {}  # "name-server" (lower) → Name-Realm-Region
    for e in hist.values():
        p = e.get("player", "") if isinstance(e, dict) else ""
        parts = p.split("-")
        if len(parts) >= 3:
            mine[(parts[0] + "-" + server_slug("-".join(parts[1:-1]))).lower()] = p
    if not mine:
        raise ValueError("vet inte vilka karaktärer som är dina än – spela in en pull eller nyckel först")
    fields = ("code startTime fights(killType: Encounters) { id encounterID name kill startTime endTime difficulty"
              " keystoneLevel bossPercentage fightPercentage averageItemLevel friendlyPlayers }"
              " masterData { actors(type: \"Player\") { id name server } }")
    now = time.time() * 1000
    since = now - days * 86400 * 1000
    reports = []
    # your own uploads (Archon) – at once after the upload
    for u in sorted(set((wcl_load().get("users") or {}).values())):
        reports += wcl_query(
            "query($u:Int,$from:Float,$to:Float){ reportData { reports(userID:$u, startTime:$from, endTime:$to,"
            " limit: 25) { data { " + fields + " } } } }",
            {"u": u, "from": since, "to": now})["reportData"]["reports"]["data"]
    # and every report your characters are in – a raid someone else in the guild logged
    for p in sorted(set(mine.values())):
        parts = p.split("-")
        char = wcl_query(
            "query($n:String,$s:String,$r:String){ characterData { character(name:$n, serverSlug:$s, serverRegion:$r)"
            " { recentReports(limit: 15) { data { " + fields + " } } } } }",
            {"n": parts[0], "s": server_slug("-".join(parts[1:-1])), "r": parts[-1].lower()})["characterData"]["character"]
        reports += [x for x in ((char or {}).get("recentReports") or {}).get("data") or [] if x["startTime"] >= since - 86400 * 1000]
    reports = list({x["code"]: x for x in reports}.values())
    urls = {e.get("url") for e in hist.values() if isinstance(e, dict) and e.get("url")}
    out, wipes = [], {}
    for rep in reports:
        actors = {a["id"]: mine.get((a["name"] + "-" + server_slug(a.get("server") or "")).lower())
                  for a in (rep.get("masterData") or {}).get("actors") or []}
        for f in rep.get("fights") or []:
            player = next((actors[i] for i in f.get("friendlyPlayers") or [] if actors.get(i)), None)
            url = f"{WCL}/reports/{rep['code']}#fight={f['id']}"
            if not player or url in urls:
                continue
            started = (rep["startTime"] + f["startTime"]) / 1000
            e = {"code": rep["code"], "fight": f["id"], "url": url, "player": player, "name": f["name"],
                 "started": started, "length": (f["endTime"] - f["startTime"]) / 1000,
                 "avgIlvl": round(f["averageItemLevel"], 2) if f.get("averageItemLevel") else None}
            if f.get("keystoneLevel"):
                e.update(kind="mplus", difficulty="Mythic+", level=f["keystoneLevel"], encounterId=None,
                         result="timed" if f.get("kill") else "depleted")
                if any(o.get("player") == player and o.get("kind") == "mplus" and o.get("name") == f["name"]
                       and abs((o.get("started") or 0) - started) < MISSING_KEY_SAME for o in hist.values()):
                    continue
            elif f.get("difficulty") in WCL_DIFFICULTIES:
                e.update(kind="raid", difficulty=WCL_DIFFICULTIES[f["difficulty"]], encounterId=str(f["encounterID"]),
                         result="kill" if f.get("kill") else "wipe", bossPercentage=f.get("bossPercentage"))
                if _same_pull(hist, e):
                    continue
                if not f.get("kill"):
                    group = (player, e["encounterId"], e["difficulty"], _evening(started))
                    if group not in wipes or (f.get("bossPercentage") or 100) < (wipes[group].get("bossPercentage") or 100):
                        wipes[group] = e
                    continue
            else:
                continue
            out.append(e)
    for (player, enc, diff, evening), e in wipes.items():  # the best wipe – unless that evening has one already
        if not any(o.get("player") == player and str(o.get("encounterId")) == enc and o.get("difficulty") == diff
                   and o.get("result") == "wipe" and _evening(o.get("started") or 0) == evening for o in hist.values()):
            out.append(e)
    # the same pull in several reports (everyone in the guild logged the raid): once, your own upload first
    seen = []
    for e in out:
        tol = SAME_PULL if e["kind"] == "raid" else MISSING_KEY_SAME
        if not any(o["player"] == e["player"] and o["name"] == e["name"] and abs(o["started"] - e["started"]) < tol
                   for o in seen):
            seen.append(e)
    out = sorted(seen, key=lambda e: -e["started"])
    for e in out:
        e["id"] = e["url"]
    return out


def wow_add_missing(items):
    """The ticked ones from wow_missing into the history, with your row of the log's numbers (one
    Warcraft Logs call each). Returns how many were added."""
    n = 0
    for e in items:
        wcl = {"code": e["code"], "fight": e["fight"], "kill": e["result"] in ("kill", "timed"), "url": e["url"]}
        stats = wcl_stats(wcl)
        meta = {k: e.get(k) for k in ("player", "kind", "name", "difficulty", "level", "result", "started",
                                      "encounterId", "avgIlvl")}
        meta.update(fight=e.get("length"), wcl=wcl)
        before = len(wow_history())
        wow_history_add(meta, stats)
        n += len(wow_history()) > before
    return n


REPORTS_READ = CACHE_DIR / "wcl-reports-read.json"


def reports_read(code=None):
    """When each report's pulls were read (code → time); with a code: mark it read now."""
    try:
        seen = json.loads(REPORTS_READ.read_text())
    except (OSError, ValueError):
        seen = {}
    if code:
        seen[code] = time.time()
        REPORTS_READ.parent.mkdir(parents=True, exist_ok=True)
        REPORTS_READ.write_text(json.dumps(seen))
    return seen


# ---------------------------------------------------------- seasons
# (22 Oct, the user's wish: WoW Stats and CS2 Stats show the current season; older ones are
# archived but can still be chosen.) A pull/key/match belongs to the season it was played in (by
# time). A new WoW season is seen in Warcraft Logs (a key's report says "Mythic+ Season 3" – no
# extra calls), a new CS2 season in CS2's news on Steam ("Premier Season Six has begun", read once
# a day by the service – the user's choice).
SEASONS = WOW_HISTORY.with_name("seasons.json")
WOW_SEASONS_START = [  # before Warcraft Logs told us: Midnight season 2 began on EU's reset 19 Aug 2026
    {"key": "7-1", "name": "Midnight säsong 1", "start": 0, "told": True},
    {"key": "7-2", "name": "Midnight säsong 2", "start": 1787112000, "told": True}]
WOW_RESET = {"eu": (2, 4), "us": (1, 15), "kr": (3, 23), "tw": (3, 23)}  # weekday (Mon = 0), hour UTC
CS2_NEWS = "https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=730&count=100&maxlength=300&feeds=steam_community_announcements"
CS2_NEWS_EVERY = 24 * 3600
NUMBER_WORDS = {w: i for i, w in enumerate("zero one two three four five six seven eight nine ten eleven twelve "
                                           "thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty".split())}


def seasons():
    try:
        s = json.loads(SEASONS.read_text())
    except (OSError, ValueError):
        s = {}
    s.setdefault("wow", [dict(x) for x in WOW_SEASONS_START])
    s.setdefault("cs2", [])
    return s


def _save_seasons(s):
    SEASONS.parent.mkdir(parents=True, exist_ok=True)
    tmp = SEASONS.with_suffix(".tmp")
    tmp.write_text(json.dumps(s, ensure_ascii=False))
    tmp.replace(SEASONS)


def _season_key(key):
    return tuple(int(x) for x in str(key).split("-"))


def last_reset(t, region="eu"):
    """The weekly reset at or before time t (a season begins on one)."""
    day, hour = WOW_RESET.get(region.lower(), WOW_RESET["eu"])
    d = datetime.fromtimestamp(t, timezone.utc)
    r = d.replace(hour=hour, minute=0, second=0, microsecond=0).timestamp() - (d.weekday() - day) % 7 * 86400
    return r if r <= t else r - 7 * 86400


def wow_season_seen(zone, start_ms, region="eu"):
    """A Warcraft Logs report's zone: "Mythic+ Season N" of an expansion later than the newest
    known season = a new season from the reset before that report. Returns it, or None."""
    m = re.fullmatch(r"Mythic\+ Season (\d+)", (zone or {}).get("name") or "")
    exp = ((zone or {}).get("expansion") or {})
    if not m or not exp.get("id"):
        return None
    key = f"{exp['id']}-{m.group(1)}"
    s = seasons()
    if _season_key(key) <= max(_season_key(x["key"]) for x in s["wow"]):
        return None
    new = {"key": key, "name": f"{exp.get('name', '')} säsong {m.group(1)}".strip(),
           "start": last_reset(start_ms / 1000, region)}
    s["wow"].append(new)
    _save_seasons(s)
    return new


def cs2_season_check(force=False):
    """CS2's news on Steam: every "Premier Season N" start, once a day. Returns the new ones."""
    s = seasons()
    if not force and time.time() - s.get("cs2Checked", 0) < CS2_NEWS_EVERY:
        return []
    import urllib.request
    with urllib.request.urlopen(CS2_NEWS, timeout=20) as r:
        items = json.loads(r.read())["appnews"]["newsitems"]
    found = {}
    for n in items:
        text = f"{n.get('title', '')}\n{n.get('contents', '')}"
        for w in re.findall(r"Premier Season (\w+) (?:has begun|is here)", text, re.I) + \
                re.findall(r"^Season (\d+)\b", n.get("title", ""), re.I):
            num = int(w) if w.isdigit() else NUMBER_WORDS.get(w.lower())
            if num:
                found[num] = min(found.get(num, n["date"]), n["date"])
    known = {x["key"] for x in s["cs2"]}
    first = not s.get("cs2Checked")  # the first check fills in the seasons already begun – not news
    new = []
    for num, start in sorted(found.items()):
        if str(num) not in known:
            e = {"key": str(num), "name": f"Season {num}", "start": start, "told": first}
            s["cs2"].append(e)
            new.append(e)
    s["cs2"].sort(key=lambda x: int(x["key"]))
    s["cs2Checked"] = time.time()
    _save_seasons(s)
    return [e for e in new if not e.get("told")]


def season_list(game, entries):
    """The seasons to choose between on a Stats page: the current one first, then the archived
    ones you played in (newest first). Each with its time span."""
    ss = sorted(seasons()[game], key=lambda x: x["start"])
    out = []
    for i, x in enumerate(ss):
        end = ss[i + 1]["start"] if i + 1 < len(ss) else None
        n = sum(1 for e in entries if (e.get("started") or 0) >= x["start"] and (end is None or (e.get("started") or 0) < end))
        if end is None or n:
            out.append({"key": x["key"], "name": x["name"], "start": x["start"], "end": end, "count": n,
                        "current": end is None})
    return out[::-1]


def in_season(entries, chosen):
    if not chosen:
        return entries
    return [e for e in entries if (e.get("started") or 0) >= chosen["start"]
            and (chosen["end"] is None or (e.get("started") or 0) < chosen["end"])]


def spec_of_pulls(own):
    """Each pull's spec: its own, else the nearest pull's within 3 hours (wipes often have no row
    of their own, and nobody changes spec between two pulls in a row)."""
    known = sorted((e.get("started") or 0, e["spec"]) for e in own if e.get("spec"))
    out = {}
    for e in own:
        if e.get("spec"):
            out[id(e)] = e["spec"]
            continue
        t = e.get("started") or 0
        near = min(known, key=lambda k: abs(k[0] - t), default=None)
        if near and abs(near[0] - t) < 3 * 3600:
            out[id(e)] = near[1]
    return out


def wow_overview(folder, player="", days=0, season="", spec=""):
    """The WoW Stats page: per raid difficulty and boss your best and median parse, kills, wipes,
    fastest kill, best DPS/HPS and item level (like Warcraft Logs' character page), per dungeon your
    best key and parses, and the parses and item level over time. season = its key ("" = the
    current one), days = only the last days of it, spec = one of the character's specs ("" = the
    one played last, "all" = all of them – parses only compare within a spec, 1 Nov the user)."""
    for v in video_files(folder):  # videos from before the history (or fetched in the window)
        if v.get("kind") in ("raid", "mplus") and v.get("player"):
            wow_history_add(v)
    entries = list(wow_history().values())
    players = []
    for e in sorted(entries, key=lambda e: -(e.get("started") or 0)):
        if e.get("player") and e["player"] not in players:
            players.append(e["player"])
    player = player if player in players else (players[0] if players else "")
    since = time.time() - days * 86400 if days else 0
    own = [e for e in entries if e.get("player") == player]
    seasons_ = season_list("wow", own)
    chosen = next((x for x in seasons_ if x["key"] == season), seasons_[0])
    mine = sorted((e for e in in_season(own, chosen) if (e.get("started") or 0) >= since),
                  key=lambda e: e.get("started") or 0)
    pull_spec = spec_of_pulls(own)
    specs = []
    for e in reversed(mine):
        sp = pull_spec.get(id(e))
        if sp and sp not in [x["spec"] for x in specs]:
            specs.append({"spec": sp, "pulls": 0})
    for e in mine:
        for x in specs:
            if x["spec"] == pull_spec.get(id(e)):
                x["pulls"] += 1
    if spec != "all":
        spec = spec if spec in [x["spec"] for x in specs] else (specs[0]["spec"] if specs else "")
        if spec:
            mine = [e for e in mine if pull_spec.get(id(e)) == spec]
    with_row = [e for e in mine if e.get("spec")]
    # class and spec: the season's latest, else the character's (a new season with nothing yet)
    last = with_row[-1] if with_row else max((e for e in own if e.get("spec") and spec in ("all", "", e["spec"])),
                                             key=lambda e: e.get("started") or 0, default={})

    def amount(e):
        return e.get("hps") if e.get("role") == "healers" else e.get("dps")

    def boss_rows(es, key):
        groups = {}
        for e in es:
            groups.setdefault(e.get(key) or e.get("name"), []).append(e)
        rows = []
        for _, g in groups.items():
            done = [e for e in g if e.get("result") in ("kill", "timed")]
            parses = [e["parse"] for e in done if e.get("parse") is not None]
            best = max(done, key=lambda e: e["parse"] if e.get("parse") is not None else -1, default=None)
            rows.append({
                "name": g[-1].get("name"), "encounterId": g[-1].get("encounterId"), "pulls": len(g),
                "kills": len(done), "wipes": sum(e.get("result") in ("wipe", "depleted") for e in g),
                "best": max(parses) if parses else None,
                "median": round(statistics.median(parses)) if parses else None,
                "ilvlParse": max((e["ilvlParse"] for e in done if e.get("ilvlParse") is not None), default=None),
                "amount": max((amount(e) or 0 for e in done), default=0) or None,
                "fastest": min((e.get("fight") or 0 for e in done), default=0) or None,
                "ilvl": best.get("ilvl") if best else None, "url": (best or {}).get("url") or g[-1].get("url"),
                "avgIlvl": best.get("avgIlvl") if best else None,
                "spec": (best or g[-1]).get("spec") or "", "last": g[-1].get("started"),
                "bestLevel": max((e.get("level") or 0 for e in done), default=0) or None,
                "topLevel": max((e.get("level") or 0 for e in g), default=0) or None,
                # the arrow: your latest parse here against the one before
                "lastParse": parses[-1] if parses else None, "prevParse": parses[-2] if len(parses) > 1 else None,
            })
        return rows

    def before_last_day(es):
        last = time.localtime(max((e.get("started") or 0 for e in es), default=0))[:3]
        return [e for e in es if e.get("started") and time.localtime(e["started"])[:3] != last]

    def averages(es):
        """Best/median average per raid difficulty and for the keys – for the tiles' arrows."""
        out = {"raid": {}}
        for d in {e.get("difficulty") for e in es if e.get("kind") == "raid"}:
            rs = [r for r in boss_rows([e for e in es if e.get("kind") == "raid" and e.get("difficulty") == d], "encounterId")
                  if r["best"] is not None]
            if rs:
                out["raid"][d] = {"best": round(sum(r["best"] for r in rs) / len(rs), 1),
                                  "median": round(sum(r["median"] for r in rs) / len(rs), 1)}
        rs = [r for r in boss_rows([e for e in es if e.get("kind") == "mplus"], "name") if r["best"] is not None]
        out["mplus"] = {"best": round(sum(r["best"] for r in rs) / len(rs), 1),
                        "median": round(sum(r["median"] for r in rs) / len(rs), 1)} if rs else {}
        return out

    raid = {}
    for d in DIFF_ORDER + sorted({e.get("difficulty") for e in mine if e.get("kind") == "raid"} - set(DIFF_ORDER) - {None}):
        es = [e for e in mine if e.get("kind") == "raid" and e.get("difficulty") == d]
        if not es:
            continue
        rows = sorted(boss_rows(es, "encounterId"), key=lambda r: r.get("encounterId") or 0)
        ranked = [r for r in rows if r["best"] is not None]
        raid[d] = {"bosses": rows,
                   "best": round(sum(r["best"] for r in ranked) / len(ranked), 1) if ranked else None,
                   "median": round(sum(r["median"] for r in ranked) / len(ranked), 1) if ranked else None,
                   "kills": sum(r["kills"] for r in rows), "pulls": sum(r["pulls"] for r in rows)}
    keys = [e for e in mine if e.get("kind") == "mplus"]
    dungeons = sorted(boss_rows(keys, "name"), key=lambda r: -(r["bestLevel"] or 0))
    ranked = [r for r in dungeons if r["best"] is not None]
    trend = [{"name": e.get("name"), "difficulty": e.get("difficulty"), "level": e.get("level"), "kind": e.get("kind"),
              "parse": e["parse"], "ilvl": e.get("ilvl"), "avgIlvl": e.get("avgIlvl"), "started": e.get("started"),
              "url": e.get("url")}
             for e in mine if e.get("parse") is not None][-40:]
    name, realm, region = (player.split("-")[0], *player.split("-", 1)[1].rsplit("-", 1)) if player.count("-") >= 2 else (player, "", "")
    return {
        "players": players, "player": player, "name": name, "realm": realm, "region": region,
        "seasons": seasons_, "season": chosen["key"], "specs": specs, "chosenSpec": spec or "all",
        "class": last.get("class", ""), "spec": last.get("spec", ""), "role": last.get("role", ""),
        "ilvl": next((e["ilvl"] for e in reversed(mine) if e.get("ilvl")), None),
        "wclUrl": f"{WCL}/character/{region.lower()}/{server_slug(realm)}/{name.lower()}" if region else "",
        "difficulties": list(raid), "raid": raid,
        "mplus": {"dungeons": dungeons, "runs": len(keys), "timed": sum(e.get("result") == "timed" for e in keys),
                  "best": round(sum(r["best"] for r in ranked) / len(ranked), 1) if ranked else None,
                  "median": round(sum(r["median"] for r in ranked) / len(ranked), 1) if ranked else None},
        # the tiles' arrows: against how it was before the latest day you raided / ran keys
        "before": {"raid": averages(before_last_day([e for e in mine if e.get("kind") == "raid"]))["raid"],
                   "mplus": averages(before_last_day(keys))["mplus"]},
        "trend": trend, "missing": sum(1 for e in mine if e.get("result") in ("kill", "timed") and not e.get("spec")),
    }


# Every finished match is kept here too, so CS2 Stats keeps it when the video and its card go
# (removed by hand or above the folder's limit) – like the WoW history (22 Oct, the user's wish)
CS2_HISTORY = WOW_HISTORY.with_name("cs2-history.json")
CS2_TREND_KEYS = ("kd", "adr", "kast", "hs", "ttd", "cp", "kpr", "dpr", "reaction", "firstShot", "spray", "strafe")


def cs2_history():
    try:
        return json.loads(CS2_HISTORY.read_text())
    except (OSError, ValueError):
        return {}


def cs2_game_stats(meta):
    """Your numbers from the game's own messages (GSI) – kills, headshots, deaths, rounds – for a
    match without a read demo: every finished match with rounds counts, not deathmatch."""
    if meta.get("result") not in ("win", "loss", "tie") or not cs2_has_rounds(meta.get("mode")):
        return None
    marks = meta.get("markers") or []
    kills = [m for m in marks if m.get("kind") == "kill"]
    deaths = sum(m.get("kind") == "death" for m in marks)
    rounds = sum(m.get("kind") == "round" for m in marks) or sum(map(int, re.findall(r"\d+", meta.get("score") or ""))) or 0
    hs = sum("HS" in m.get("text", "") for m in kills)
    return {"kills": len(kills), "deaths": deaths, "kd": round(len(kills) / max(deaths, 1), 2),
            "hs": round(100 * hs / len(kills)) if kills else None,
            "kpr": round(len(kills) / rounds, 2) if rounds else None,
            "dpr": round(deaths / rounds, 2) if rounds else None, "fromGame": True}


def cs2_history_add(metas):
    """Finished matches into the history: the demo's numbers, else the game's (when the match is
    saved, when the demo is read, and for older ones)."""
    hist, changed = cs2_history(), False
    for v in metas:
        st = v.get("demoStats") or cs2_game_stats(v)
        if not st:
            continue
        rounds = sum(map(int, re.findall(r"\d+", v.get("score") or "")))
        if v.get("demoStats") and rounds:
            st = dict(st, kpr=round(st["kills"] / rounds, 2), dpr=round(st["deaths"] / rounds, 2))
        if v.get("demoStats") and "clutchVs" not in st and v.get("demoRounds"):  # read before 1vX was kept
            vs = [rd["clutch"] for rd in v["demoRounds"] if rd.get("clutch")]
            st = dict(st, clutchVs={str(n): [vs.count(n), vs.count(n) + vs.count(-n)] for n in range(1, 6)})
        # aces: the game's own kill markers (every match), else the demo's
        aces = sum(m.get("kind") == "kill" and m.get("text", "").startswith("ACE") for m in v.get("markers") or [])
        st = dict(st, aces=aces or (st.get("multi") or {}).get("ACE", 0))
        e = {k: v.get(k) for k in ("file", "name", "difficulty", "score", "result", "started", "map", "mode")}
        st = cs2_leetify_shown(st, v.get("leetify"))
        e["stats"] = st  # only yours – the averages
        if v.get("demoPlayers"):
            others = (v.get("leetify") or {}).get("players") or {}
            e["players"] = [cs2_leetify_shown(p, v.get("leetify") if p.get("me") else {"stats": others.get(p["name"])}, keep=False)
                            for p in v["demoPlayers"]]  # everyone, shown under the match
        key = str(int(v.get("started", 0)))
        if v.get("demoServer") or v.get("demoFile"):
            e["server"] = v.get("demoServer") or ""
            e["demoDir"] = Path(v.get("demoFile") or "").parent.name
        if v.get("leetify"):
            lt = v["leetify"]
            e["leetify"] = {"none": True} if lt.get("none") else \
                {"id": lt.get("id"), "source": lt.get("source"),
                 "stats": {k: (lt.get("stats") or {}).get(k) for k in LEETIFY_SHORT}}
        if (hist.get(key) or {}).get("manual") is not None:
            e["manual"] = hist[key]["manual"]
        if cs2_private(e, hist) is None:  # casual, rush, wingman … on Valve's servers – not kept
            if hist.pop(key, None) is not None:
                changed = True
            continue
        if hist.get(key) != e:
            hist[key], changed = e, True
    if changed:
        CS2_HISTORY.parent.mkdir(parents=True, exist_ok=True)
        tmp = CS2_HISTORY.with_suffix(".tmp")
        tmp.write_text(json.dumps(hist, ensure_ascii=False))
        tmp.replace(CS2_HISTORY)


# Your real numbers = Premier/Competitive on Valve's servers (24 Oct, the user: Saturdays on
# friends' private server – other maps, for fun, not always sober – gave a crooked picture). Private
# servers are under PRIVAT in CS2 Stats: a demo from another server, your own `record`, a workshop map,
# and (15 Nov, the user) every Competitive/Premier match until Valve's demo has been read or Leetify has it.
# Everything else on Valve's servers (casual, rush, wingman, deathmatch …) is in neither (31 Oct, the
# user). A match can be moved by hand (the match unfolded → Flytta till …).
OFFICIAL_MODES = ("competitive", "premier")


def cs2_private(e, hist=None):
    """True = PRIVAT, False = CS2 Stats, None = not in CS2 Stats at all."""
    manual = e.get("manual") if "manual" in e else \
        ((hist if hist is not None else cs2_history()).get(str(int(e.get("started") or 0))) or {}).get("manual")
    if manual is not None:
        return bool(manual)
    server = e.get("server") if "server" in e else e.get("demoServer")
    demo_dir = e.get("demoDir") if "demoDir" in e else (Path(e["demoFile"]).parent.name if e.get("demoFile") else None)
    mode = (e.get("mode") or e.get("difficulty") or "").lower()
    if server and not re.match(r"valve\b", server, re.I):
        return True
    if not server and demo_dir is not None and demo_dir != "replays":  # your own `record` – Valve's come from Watch → Your Matches
        return True
    if "workshop" in (e.get("map") or "").lower():
        return True
    if mode not in OFFICIAL_MODES:
        return None
    # 15 Nov, the user: only a Valve server counts – friends' servers say "competitive" too and play MR12
    # like Valve, so a match is PRIVAT until Valve's demo (Watch → Your Matches) has been read or
    # Leetify (Valve's matches only) has it
    return not (server or demo_dir == "replays" or (e.get("leetify") or {}).get("id"))


# ---------------------------------------------------------------- Leetify (15 Nov, the user's wish)
# Leetify's public API (api-public-docs.cs-prod.leetify.com; the user's own key in LEETIFY_KEY, 600):
# /v3/profile/matches has only Valve's matches (Premier = "matchmaking", Competitive, Wingman), about
# the last 100. A recording found there is official without a demo (friends' servers play
# "competitive" MR12 too) and gets Leetify's own numbers for you – the site's Time to Damage is
# `reaction_time` (s), Crosshair Placement `preaim` (°). finished_at is about when the match began.
# One call covers every waiting match; asked LEETIFY_STEPS after each match ends, then given up.
LEETIFY_API = "https://api-public.cs-prod.leetify.com"
LEETIFY_KEY = CONFIG_DIR / "leetify.key"
LEETIFY_STATE = CACHE_DIR / "leetify.json"  # {"last": the last call}
LEETIFY_STEPS = (3 * 60, 15 * 60, 3600, 3 * 3600, 12 * 3600, 24 * 3600, 48 * 3600)  # Leetify needs Valve's demo first
LEETIFY_PAIR = 45 * 60  # finished_at vs. our start (after the warmup)
LEETIFY_SHORT = ("leetify_rating", "reaction_time", "preaim", "spray_accuracy", "counter_strafing_shots_good_ratio",
                 "accuracy_head", "accuracy_enemy_spotted", "dpr")  # kept in the CS2 Stats history (dpr = damage
                                                                    # per round = our adr, not our dpr: deaths)


# One value per measure (15 Nov, the user: ours and Leetify's side by side was too much): where the
# match is on Leetify, its ADR, TTD, sikte, spray and counter-strafe replace ours (ours stays in "own");
# the same in the window (Main.qml leetifyShown) and for Kakan (ai/cs2tools.py). Everyone in the match since
# 29 Dec ("players": name → numbers, one more call per match)
LEETIFY_SHOWN = (("adr", "dpr", 1, 1), ("ttd", "reaction_time", 1000, 0), ("cp", "preaim", 1, 1),
                 ("spray", "spray_accuracy", 100, 0), ("strafe", "counter_strafing_shots_good_ratio", 100, 0))


def cs2_leetify_shown(stats, leetify, keep=True):
    """stats with Leetify's values where it has them; "leetifyKeys" = those, "own" = ours (keep)."""
    lt = (leetify or {}).get("stats") or {}
    out = dict(stats or {})
    keys, own = [], {}
    for ours, theirs, mul, nd in LEETIFY_SHOWN:
        val = lt.get(theirs)
        if isinstance(val, (int, float)) and not isinstance(val, bool):
            own[ours] = out.get(ours)
            out[ours] = round(val * mul, nd) if nd else round(val * mul)
            keys.append(ours)
    if keys:
        out["leetifyKeys"] = keys
        if keep:
            out["own"] = own
    return out


def leetify_key():
    try:
        return LEETIFY_KEY.read_text().strip() or None
    except OSError:
        return None


def _leetify_get(path, key):
    req = urllib.request.Request(LEETIFY_API + path, headers={"_leetify_key": key, "Accept": "application/json",
                                                              "User-Agent": "GOBLINCAKES-recorder"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read())


def leetify_matches(steamid):
    """Your latest Valve matches on Leetify (a list), None without a key. Raises on network errors."""
    key = leetify_key()
    if not key or not steamid:
        return None
    import urllib.parse  # noqa: PLC0415
    data = _leetify_get(f"/v3/profile/matches?steam64_id={urllib.parse.quote(str(steamid))}", key)
    return data if isinstance(data, list) else (data.get("matches") or [])


def leetify_players(match_id):
    """Everyone in the match on Leetify: {name: the numbers we show} – {} when it didn't work (ours are shown then).
    Two with the same name are left out: the demo's list has only names."""
    key = leetify_key()
    if not key or not match_id:
        return {}
    for wait in (0, 3):
        time.sleep(wait)
        try:
            people = _leetify_get(f"/v2/matches/{match_id}", key).get("stats") or []
            break
        except (OSError, ValueError, AttributeError):  # no network, a busy service: once more
            continue
    else:
        return {}
    names = [p.get("name") for p in people]
    return {p["name"]: {theirs: p.get(theirs) for _, theirs, _, _ in LEETIFY_SHOWN}
            for p in people if p.get("name") and names.count(p["name"]) == 1}


def _leetify_time(m):
    try:
        return datetime.fromisoformat(str(m.get("finished_at")).replace("Z", "+00:00")).timestamp()
    except ValueError:
        return None


def leetify_pair(meta, matches):
    """The Leetify match that is this recording, or None: the same map, the same score when the
    recording saw the end, and the closest start within LEETIFY_PAIR."""
    best = None
    ours = sorted(map(int, re.findall(r"\d+", meta.get("score") or ""))) if meta.get("result") in ("win", "loss", "tie") else []
    for m in matches:
        t = _leetify_time(m)
        if m.get("map_name") != meta.get("map") or t is None:
            continue
        d = abs(t - meta.get("started", 0))
        if d > LEETIFY_PAIR:
            continue
        if ours and ours != sorted(int(ts.get("score") or 0) for ts in m.get("team_scores") or []):
            continue
        if best is None or d < best[0]:
            best = (d, m)
    return best[1] if best else None


def leetify_entry(m, steamid):
    """What a match keeps from Leetify: the match and your numbers."""
    stats = m.get("stats") or []
    me = next((p for p in stats if str(p.get("steam64_id")) == str(steamid)), None) or (stats[0] if len(stats) == 1 else {})
    return {"id": m.get("id"), "source": m.get("data_source"), "code": m.get("data_source_match_id"),
            "started": _leetify_time(m), "stats": {k: v for k, v in me.items() if k not in ("name", "steam64_id")}}


def leetify_waiting(folder):
    """The recorded Premier/Competitive matches not yet looked up (no "leetify"), oldest first –
    not the ones a demo already showed were on another server."""
    out = []
    for v in video_files(folder):
        if v.get("kind") != "cs2" or "leetify" in v or (v.get("mode") or "").lower() not in OFFICIAL_MODES:
            continue
        server = v.get("demoServer")
        if server and not re.match(r"valve\b", server, re.I):
            continue
        out.append(v)
    return sorted(out, key=lambda v: v.get("started", 0))


def leetify_due(waiting, now, last):
    """True when one of the waiting matches has passed a step in LEETIFY_STEPS since the last call."""
    for v in waiting:
        end = v.get("started", 0) + (v.get("duration") or 0)
        if any(last < end + step <= now for step in LEETIFY_STEPS) or (last == 0 and now > end + LEETIFY_STEPS[0]):
            return True
    return False


def leetify_check(folder, now=None, force=False):
    """Looks the waiting matches up (when due, or force): found → "leetify" in the match's .json
    and CS2 Stats; still missing 48 h after the end → {"none": true} (PRIVAT, not asked again).
    Returns {"found": [files], "none": [files]} or {"error": text}; {} when nothing was due."""
    now = now or time.time()
    waiting = leetify_waiting(folder)
    try:
        state = json.loads(LEETIFY_STATE.read_text())
    except (OSError, ValueError):
        state = {}
    if not waiting or not leetify_key() or not (force or leetify_due(waiting, now, state.get("last", 0))):
        return {}
    steamid = next((v["steamid"] for v in reversed(waiting) if v.get("steamid")), "")
    if not steamid:
        steamid = next((v["steamid"] for v in reversed(video_files(folder)) if v.get("kind") == "cs2" and v.get("steamid")), "")
    state["last"] = now
    LEETIFY_STATE.parent.mkdir(parents=True, exist_ok=True)
    LEETIFY_STATE.write_text(json.dumps(state))
    try:
        matches = leetify_matches(steamid)
    except Exception as e:  # noqa: BLE001 – no network, Leetify down, a wrong key: the next step tries again
        return {"error": str(e)}
    if matches is None:
        return {}
    found, gone = [], []
    for v in waiting:
        m = leetify_pair(v, matches)
        end = v.get("started", 0) + (v.get("duration") or 0)
        if not m and now - end < LEETIFY_STEPS[-1]:
            continue
        path = Path(v["path"]).with_suffix(".json")
        data = json.loads(path.read_text())
        data["leetify"] = dict(leetify_entry(m, steamid), players=leetify_players(m.get("id"))) if m else {"none": True}
        path.write_text(json.dumps(data, ensure_ascii=False, indent=1))
        cs2_history_add([data])
        (found if m else gone).append(v["file"])
    return {"found": found, "none": gone}


def cs2_set_private(started, private):
    """Moved by hand to PRIVAT (True) or CS2 Stats (False)."""
    hist = cs2_history()
    key = str(int(started))
    if key not in hist:
        return False
    hist[key]["manual"] = bool(private)
    tmp = CS2_HISTORY.with_suffix(".tmp")
    tmp.write_text(json.dumps(hist, ensure_ascii=False))
    tmp.replace(CS2_HISTORY)
    # 15 Nov, the user: moved to PRIVAT = a friends' server, no Valve demo is coming – the same as
    # Klar utan demo (the whole video goes, the clips and the card stay; Välj demo … still works)
    if private and hist[key].get("file"):
        meta = (Path(load_config()["folder"]) / hist[key]["file"]).with_suffix(".json")
        try:
            waiting = json.loads(meta.read_text()).get("demo") == "waiting"
        except (OSError, ValueError):
            waiting = False
        if waiting:
            cs2_demo_skip(meta)
    return True


def cs2_overview(folder, count=10, season="", private=False):
    """The CS2 Stats page: your finished matches (the demo's numbers, else the game's) in the
    season (its key, "" = the current one) – the average of the last `count` (0 = all) and of as
    many before them (the arrows; with all: the last 10 against the rest), each map, the guns, and
    the matches for the over-time charts."""
    vids = [v for v in video_files(folder) if v.get("kind") == "cs2"]
    cs2_history_add(vids)  # from before the history
    hist = cs2_history()
    for m in hist.values():  # the card in Inspelningar, while it is there
        f = Path(folder) / (m.get("file") or "")
        m["path"] = str(f) if m.get("file") and f.with_suffix(".json").is_file() else ""
    kinds = [(m, cs2_private(m, hist)) for m in hist.values()]
    side = [m for m, k in kinds if k == private]
    other = sum(k == (not private) for m, k in kinds)
    seasons_ = season_list("cs2", side)
    chosen = next((x for x in seasons_ if x["key"] == season), seasons_[0] if seasons_ else None)
    ms = sorted(in_season(side, chosen), key=lambda v: v.get("started", 0))
    # the matches waiting for a demo that can still become official (15 Nov, the user): not one Leetify
    # never had (a friends' server – no Valve demo is coming), not one moved to PRIVAT by hand; none on PRIVAT
    waiting = 0 if private else sum(
        1 for v in vids if v.get("demo") == "waiting" and not (v.get("leetify") or {}).get("none")
        and (hist.get(str(int(v.get("started") or 0))) or {}).get("manual") is not True)
    n = count or 10
    recent = ms[-count:] if count else ms
    before = ms[-2 * n:-n] if len(ms) > n else []
    after = ms[-n:] if not count else recent  # what the arrows compare with `before`

    def avg(key, of=recent):
        xs = [m["stats"].get(key) for m in of if m["stats"].get(key) is not None]
        return round(sum(xs) / len(xs), 2) if xs else None

    def per(key, of=recent):
        xs = [m["stats"][key] for m in of if key in m["stats"]]
        return round(sum(xs) / len(xs), 2) if xs else None

    per_keys = ("kills", "deaths", "assists", "entryWon", "entryLost", "trades", "clutchWon",
                "clutches", "flashed", "teamFlashed", "flashAssists", "heDmg", "fireDmg")
    maps = {}
    for m in ms:
        g = maps.setdefault(cs2_shown_name(m.get("name", "?")), [])
        g.append(m)
    guns = {}
    for m in recent:
        for w in m["stats"].get("weapons", []):
            g = guns.setdefault(w["name"], {"name": w["name"], "kills": 0, "hs": 0, "shots": 0, "hits": 0})
            for k in ("kills", "hs", "shots", "hits"):
                g[k] += w.get(k) or 0
    for g in guns.values():
        g["acc"] = round(100 * g["hits"] / g["shots"]) if g["shots"] else None
        g["hsp"] = round(100 * g["hs"] / g["kills"]) if g["kills"] else None
    clutch_vs = {str(n): [0, 0] for n in range(1, 6)}  # won, all – the chosen matches with a demo
    for m in recent:
        for n, (won, tries) in (m["stats"].get("clutchVs") or {}).items():
            clutch_vs[n][0] += won
            clutch_vs[n][1] += tries
    return {
        "count": len(recent), "all": len(ms), "waiting": waiting, "private": private, "other": other,
        "seasons": seasons_, "season": chosen["key"] if chosen else "",
        "demos": sum(not m["stats"].get("fromGame") for m in recent),
        "clutchVs": clutch_vs, "aces": sum(m["stats"].get("aces") or 0 for m in recent),
        "wins": sum(m.get("result") == "win" for m in recent), "losses": sum(m.get("result") == "loss" for m in recent),
        "avg": {k: avg(k) for k in CS2_TREND_KEYS},
        "per": {k: per(k) for k in per_keys},
        # the arrows: as many matches before (both sides only when there are some before)
        "compare": len(before), "compareTo": len(after) if before else 0,
        "now": {k: avg(k, after) for k in CS2_TREND_KEYS} | {k: per(k, after) for k in per_keys} if before else {},
        "before": {k: avg(k, before) for k in CS2_TREND_KEYS} | {k: per(k, before) for k in per_keys},
        "maps": sorted(({"name": n, "matches": len(g), "wins": sum(m.get("result") == "win" for m in g),
                         "adr": avg("adr", g), "kd": avg("kd", g)} for n, g in maps.items()), key=lambda x: -x["matches"]),
        "weapons": sorted(guns.values(), key=lambda g: -g["kills"])[:10],
        "matches": [{"path": m["path"], "name": cs2_shown_name(m.get("name", "")), "mode": m.get("difficulty", ""), "score": m.get("score", ""),
                     "result": m.get("result", ""), "started": m.get("started", 0), "demo": not m["stats"].get("fromGame"),
                     **{k: m["stats"].get(k) for k in ("kd", "adr", "kast", "hs", "ttd", "cp", "kills", "deaths")},
                     "s": {k: v for k, v in m["stats"].items() if k != "weapons"},  # unfolded under the row
                     "players": m.get("players") or []}
                    for m in ms[-30:]],
    }


def cs2_demo_process(dem, meta_path=None):
    """cs2_demo_run in its own process (pandas & co. stay out of the service and the window),
    with low priority – a demo takes some seconds of CPU, maybe while you play."""
    py = shutil.which("python3.14") or sys.executable  # the demo libraries are built for 3.14 (install-demoparser.sh)
    cmd = ["nice", "-n", "10", py, "-I", __file__, "cs2-demo", str(dem)] + ([str(meta_path)] if meta_path else [])
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
        return json.loads(r.stdout.strip().splitlines()[-1])
    except (OSError, subprocess.TimeoutExpired, ValueError, IndexError) as e:
        return {"error": f"Kunde inte läsa demon: {e}"}


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[1] == "cs2-recheck":
    print(json.dumps(cs2_demo_recheck(sys.argv[2]), ensure_ascii=False))
if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[1] == "cs2-demo":
    print(json.dumps(cs2_demo_run(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None), ensure_ascii=False))
