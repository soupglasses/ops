# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: 0BSD

# DHCP to DNS synchronization script
# Handles multiple host addresses using MAC address tracking

:local domains [:toarray "home.arpa"]
:local dnsttl "10m"
:local magiccommentbase "from-dhcp"

# Track active MAC addresses for the cleanup process.
:local activemacs [:toarray ""]

# Process phase:
:foreach lease in [/ip dhcp-server lease find] do={
  :local hostname [/ip dhcp-server lease get value-name=host-name $lease]
  :local hostaddr [/ip dhcp-server lease get value-name=address $lease]
  :local hostmac [/ip dhcp-server lease get value-name=mac-address $lease]

  # A device that sends no hostname takes its name from the comment of its static lease.
  :if ([:len $hostname] = 0) do={
    :local leasecomment [/ip dhcp-server lease get value-name=comment $lease]
    :if ($leasecomment ~ "^[a-z0-9-]+\$") do={
      :set hostname $leasecomment
    }
  }

  # Only process leases with a valid hostname and MAC.
  :if ([:len $hostname] > 0 && [:len $hostmac] > 0) do={
    :local magiccomment "$magiccommentbase ($hostmac)"
    :set activemacs ($activemacs, $hostmac)

    :foreach domain in $domains do={
      :local fqdn "$hostname.$domain"

      :local existingentry [/ip dns static find where name=$fqdn comment=$magiccomment]

      :if ([:len $existingentry] = 0) do={
        :do {
          :log info "DNS: Adding $fqdn -> $hostaddr ($hostmac)"
          /ip dns static add name=$fqdn address=$hostaddr comment=$magiccomment ttl=$dnsttl
        } on-error={
          :log warning "DNS: Failed to add $fqdn -> $hostaddr ($hostmac) - entry already exists"
        }
      } else={
        :local currentaddr ""
        :do {
          :set currentaddr [/ip dns static get value-name=address [:pick $existingentry 0]]
        } on-error={
          :set currentaddr ""
        }

        :if ($currentaddr != $hostaddr) do={
          :log info "DNS: Updating $fqdn: $currentaddr -> $hostaddr ($hostmac)"
          /ip dns static set address=$hostaddr [:pick $existingentry 0]
        } else={
          # Entry is already correct, simply continue.
        }
      }
    }
  }
}

# Cleanup phase:
:foreach dnsentry in [/ip dns static find where comment~"^$magiccommentbase \\("] do={
  :local entrycomment [/ip dns static get value-name=comment $dnsentry]
  :local entryname [/ip dns static get value-name=name $dnsentry]

  :local macstart ([:find $entrycomment "("] + 1)
  :local macend [:find $entrycomment ")" $macstart]

  :if ($macstart > 0 && $macend > $macstart) do={
    :local extractedmac [:pick $entrycomment $macstart $macend]

    :if ([:type [:find $activemacs $extractedmac]] = "nil") do={
      :log info "DNS: Removing stale entry $entryname ($extractedmac)"
      /ip dns static remove $dnsentry
    }
  } else={
    :log warning "DNS: Found entry with malformed comment: $entryname - $entrycomment"
  }
}
