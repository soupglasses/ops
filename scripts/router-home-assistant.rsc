# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: MIT

# Apply under Safe Mode after taking an encrypted off-device backup.
:if ([:len [/ip/firewall/filter/find where comment="Block server VLAN initiating to trusted LAN"]] != 1) do={:error "Expected the existing server VLAN block anchor"}
:if ([:len [/ip/dhcp-server/lease/find where address=172.21.69.9 dynamic=no]] != 1) do={:error "Expected a static lease for Home Assistant at 172.21.69.9"}

:if ([:len [/ip/firewall/address-list/find where list="nas"]] = 0) do={
    /ip/firewall/address-list/add list=nas address=nas.home.arpa comment="ops:home-assistant:nas"
}
:if ([:len [/ip/firewall/address-list/find where list="home-assistant"]] = 0) do={
    /ip/firewall/address-list/add list=home-assistant address=172.21.69.9 comment="ops:home-assistant:home-assistant"
}
:if ([:len [/ip/firewall/filter/find where comment="ops:home-assistant:http"]] = 0) do={
    /ip/firewall/filter/add chain=forward action=accept connection-state=new protocol=tcp dst-port=8123 in-interface=vlan71-servers out-interface=bridge src-address-list=nas dst-address-list=home-assistant comment="ops:home-assistant:http" place-before=[find where comment="Block server VLAN initiating to trusted LAN"]
}
