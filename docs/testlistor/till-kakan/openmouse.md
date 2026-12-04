# OpenMouse – efter nästa image
- Musregeln finns i imagen
  kör: ls /usr/lib/udev/rules.d/60-goblincakes-mice.rules
  väntat: sökvägen skrivs ut (inget "No such file")
- Musen går att öppna för den inloggade
  kör: for d in /sys/class/hidraw/hidraw*; do v=$(grep -m1 HID_ID "$d/device/uevent" | cut -d: -f2); n=/dev/$(basename "$d"); echo "$n ${v:4:4} $(getfacl -p "$n" 2>/dev/null | grep -c "^user:$USER:")"; done
  väntat: en rad per enhet: namn, tillverkarnummer och 0 eller 1. Varje rad med 3710 (Pulsar), 046D (Logitech), 1532 (Razer) eller ett annat musmärke ska sluta på 1. Rader med andra nummer får sluta på 0.
- OpenMouse finns i Config
  fråga: Öppna GOBLINCAKES Config → Program → System. Finns OpenMouse där? Tryck på den för att installera. Kommer OpenMouse fram i AppGrid?
- OpenMouse ser musen
  fråga: Starta OpenMouse från AppGrid och tryck på knappen för att ansluta en mus. Står din Pulsar-mus i listan, och kommer dess inställningar fram (DPI, polling) när du väljer den?
- Ändra DPI
  fråga: Ändra DPI ett steg i OpenMouse och ändra sedan tillbaka. Märktes ändringen på muspekaren och sparades den utan felmeddelande?
