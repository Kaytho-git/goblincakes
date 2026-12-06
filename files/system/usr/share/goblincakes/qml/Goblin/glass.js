// v2's glass tone (Config → Utseende → Glasets toning, 6 Dec): every dark tone over the glass is scaled by how
// covered the user wants it – look.glass, 0.15–0.85, from accent.py (0.62 = exactly as before).
//   import "../qml/Goblin/glass.js" as Glass
//   color: Qt.rgba(0.043, 0.063, 0.094, Glass.a(0.42, typeof look !== "undefined" ? look : null))
.pragma library

const BASE = 0.62;

function k(look) {
    const t = look && look.glass > 0 ? look.glass : BASE;
    return t / BASE;
}

// the tone's opacity at the chosen coverage (never fully covered: the glass shall still show)
function a(base, look) {
    return Math.min(0.95, base * k(look));
}
