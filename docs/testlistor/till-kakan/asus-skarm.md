# ASUS-skärmen: artefakter över DisplayPort (Nvidia)

Felsökning efter ett tips om fyra vanliga orsaker på Nvidia + Linux + DisplayPort när VRR av och lägre Hz
inte hjälpt: GSP-firmware, DSC, DRM-modesetting och att grafikminnets klocka går ner vid vila.
Inget här ändrar något bestående – klocklåset försvinner vid omstart (eller med `sudo nvidia-smi -rgc -rmc`).

Bedömning före test (17 dec, molnsessionen):
- GSP av (`nvidia.NVreg_EnableGpuFirmware=0`) går troligen inte – goblincakes-nvidia har Nvidias öppna
  kärnmodul, och där kan GSP inte stängas av. Första punkten kollar vilken modul det är.
- `nvidia-drm.modeset=1 fbdev=1` är på som standard i nyare drivrutiner – andra punkten kollar.
- Kärnparametrar läggs aldrig i /etc/default/grub på GOBLINCAKES utan med `rpm-ostree kargs --append=...`.
- DSC är den troligaste orsaken (kända fel med DSC på Nvidia/Linux, och 180 Hz på ASUS använder ofta DSC).

Så här provar du (rader utan "- " först läses inte av /testa):
  1. git pull i repomappen – sedan hämtar /testa listan.
  2. Öppna Goblin AI och skriv /testa asus-skarm. Ha något på skärmen där artefakterna brukar synas.

- Vilken kärnmodul Nvidia kör (öppen = GSP går inte att stänga av)
  kör: modinfo nvidia | grep -i -E "^(license|version)"
  väntat: "Dual MIT/GPL" = öppna modulen (GSP-tipset gäller inte); "NVIDIA" = stängda modulen
- GSP-firmware används
  kör: nvidia-smi -q | grep -i "GSP Firmware Version"
  väntat: ett versionsnummer betyder att GSP är på; N/A att den är av
- DRM-modesetting och fbdev är på
  kör: cat /sys/module/nvidia_drm/parameters/modeset /sys/module/nvidia_drm/parameters/fbdev
  väntat: Y och Y
- Kärnparametrar just nu
  kör: cat /proc/cmdline
  väntat: visar vilka nvidia-parametrar som redan finns (inget fel om de saknas)
- Vårt eget Nvidia-energiläge (för laptops)
  kör: cat /usr/lib/modprobe.d/goblincakes-nvidia-power.conf; cat /proc/driver/nvidia/params | grep -i DynamicPowerManagement
  väntat: DynamicPowerManagement 2 – bara information, påverkar normalt inte en stationär dator
- Skärmarna, upplösning och Hz
  kör: kscreen-doctor -o
  väntat: vilken utgång (DP-…) ASUS-skärmen sitter på och vilket läge den kör
- Grafikkortet och drivrutinen
  kör: nvidia-smi
  väntat: kortets namn och drivrutinens version
- Klockorna kortet klarar (till klocklåset nedan)
  kör: nvidia-smi -q -d SUPPORTED_CLOCKS | head -20
  väntat: lista med minnes- och grafikklockor
- Klocklås: lås grafikkärnan och minnet högt (bara tills omstart)
  kör: sudo nvidia-smi -lgc 1000,2500 && sudo nvidia-smi -lmc $(nvidia-smi --query-gpu=clocks.max.memory --format=csv,noheader,nounits),$(nvidia-smi --query-gpu=clocks.max.memory --format=csv,noheader,nounits)
  väntat: "GPU clocks set" och "Memory clocks set" (minneslåset kan sakna stöd på vissa kort)
- Försvann artefakterna med klocklåset?
  fråga: Titta på ASUS-skärmen en stund på skrivbordet (där felet brukar synas). Är artefakterna borta nu med klockorna låsta?
- Ta bort klocklåset igen
  kör: sudo nvidia-smi -rgc && sudo nvidia-smi -rmc
  väntat: klockorna återställda
- Färgnoggrannhet i Plasma
  fråga: Systeminställningar → Bildskärm och skärm → ASUS-skärmen → Färgnoggrannhet: välj "Föredra färgnoggrannhet" och Verkställ. Försvann artefakterna?
- DSC av i skärmens egen meny
  fråga: Skärmens knappmeny (OSD) → System Setup (eller Image) → DisplayPort Stream: byt DP 1.4 till DP 1.2 (eller DSC Off). Skärmen kan då bara 144–165 Hz – välj det i Bildskärm-inställningarna. Försvann artefakterna?
- Hur artefakterna ser ut
  fråga: Beskriv felet: streck, färgad "snö", flimmer över hela skärmen eller bara en del (t.ex. nedre högra halvan)? Mest på skrivbordet i vila eller i spel? Och vad heter skärmmodellen (står på baksidan/i OSD)?
