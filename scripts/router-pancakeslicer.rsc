# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: MIT

# Apply under Safe Mode after taking an encrypted off-device backup.
# Requires router-dhcp-to-dns.rsc uploaded as ops-dhcp-to-dns.rsc.
:if ([:len [/ip/firewall/filter/find where comment="Block server VLAN initiating to trusted LAN"]] != 1) do={:error "Expected the existing server VLAN block anchor"}
:if ([:len [/ip/dhcp-server/lease/find where comment="bambulab-a1-mini" dynamic=no]] != 1) do={:error "Expected the static printer lease"}
:if ([:len [/file/find where name="ops-dhcp-to-dns.rsc"]] != 1) do={:error "Expected the uploaded dhcp-to-dns source"}

/system/script/set [find where name="dhcp-to-dns"] source=[/file/get ops-dhcp-to-dns.rsc contents]
/ip/dns/static/remove [find where name="bambulab-a1-mini.home.arpa" comment="bambulab-a1-mini"]
/system/script/run dhcp-to-dns
:if ([:len [/ip/dns/static/find where name="bambulab-a1-mini.home.arpa" comment~"^from-dhcp "]] != 1) do={:error "Expected the printer name to come from its lease"}

:if ([:len [/ip/firewall/address-list/find where list="nas"]] = 0) do={
    /ip/firewall/address-list/add list=nas address=nas.home.arpa comment="ops:pancakeslicer:nas"
}
:if ([:len [/ip/firewall/address-list/find where list="bambulab-a1-mini"]] = 0) do={
    /ip/firewall/address-list/add list=bambulab-a1-mini address=bambulab-a1-mini.home.arpa comment="ops:pancakeslicer:printer"
}
:if ([:len [/ip/firewall/filter/find where comment="ops:pancakeslicer:printer"]] = 0) do={
    /ip/firewall/filter/add chain=forward action=accept connection-state=new protocol=tcp in-interface=vlan71-servers out-interface=bridge src-address-list=nas dst-address-list=bambulab-a1-mini comment="ops:pancakeslicer:printer" place-before=[find where comment="Block server VLAN initiating to trusted LAN"]
}
