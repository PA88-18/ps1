<#HEY:
#Server Role Services
#adfssrv - Active Directory Federation Services
#DFSR - DFS Replication
#DNS - DNS Server
#W3SVC - World Wid Web Publishing Service (IIS)
#DHCPServer - DHCP Server
#IAS - Network Policy Server (Raidus)
#appproxyctrl - Web Application Proxy Controller Service
#>

Function Update-NCPA{
    # Define the file path to ncpa.cfg
    $filePath = "C:\Program Files (x86)\Nagios\NCPA\etc\ncpa.cfg"
    # Server caps for Nagios UI
    $servername = ($env:COMPUTERNAME).ToUpper()

    $parametersToAdd = @{
        "handlers" = "nrdp"
        "parent"   = "https://server/nrdp"
        "token"    = "token"
        "hostname" = "$servername"
        "sleep"    = "300"
    }

    $lines = Get-Content $filePath

    # Loop through the lines and update the parameters
    Foreach ($parameter in $parametersToAdd.Keys) {
        $newValue = "$parameter = $($parametersToAdd[$parameter])"
        
        # Check if the parameter already exists in the file
        $existingLine = $lines | Where-Object { $_ -match "^$parameter\s*=" }

        If($existingLine) {
            # Update the existing line
            $lines = $lines | ForEach-Object {
                if ($_ -match "^$parameter\s*=") {
                    $newValue
                }
                else {
                    $_
                }
            }
        }
        Else{
            # Add the new parameter to the end of the file
            $lines += $newValue
        }
    }

    $lines | Set-Content $filePath

}

Function Create-NRDPConf{
    $null = $hshServices
    $hshServices = New-Object "System.Collections.Hashtable"
    
    $winServices = Get-wmiobject win32_service | Where-Object { 
        $_.State -notmatch "Stopped" -and
        $_.StartMode -match "Auto" -and
        $_.PathName -notmatch "policyhost.exe" -and 
        $_.Name -ne "LSM" -and 
        $_.PathName -notmatch "OSE.EXE" -and 
        $_.PathName -notmatch "OSPPSVC.EXE" -and 
        $_.PathName -notmatch "Microsoft Security Client" -and 
        $_.DisplayName -notmatch "NetSetupSvc" -and 
        $_.Caption -notmatch "Windows" -and 
        $_.PathName -notmatch "Windows" -and 
        $_.PathName -notmatch "Microsoft Monitoring Agent" -and 
        $_.PathName -notmatch "VMware Tools" -and
        $_.Name -notmatch "ClickToRunSvc" -and
        $_.Name -notmatch "MicrosoftSearchInBing" -and
        $_.PathName -notmatch "Arcserve" -and
        $_.PathName -notmatch "Novawave" -and
        $_.PathName -notmatch "Tenable"
    }

    $roleServices = Get-Service | Where-Object {
        ($_.DisplayName -like '*Active Directory*' -and $_.Status -eq "Running") -or
        ($_.DisplayName -like '*DFS*' -and $_.Status -eq "Running") -or
        ($_.DisplayName -like '*DNS Ser*'-and $_.Status -eq "Running") -or
        ($_.DisplayName -like '*World Wide*' -and $_.Status -eq "Running") -or
        ($_.DisplayName -like '*DHCPServer*' -and $_.Status -eq "Running") -or
        ($_.DisplayName -like '*Network Policy*' -and $_.Status -eq "Running") -or
        ($_.DisplayName -like '*Web Application Proxy*' -and $_.Status -eq "Running")
    }

    Foreach($service in $winServices){
        $hshServices.Add($service.DisplayName, $service.Name)
    }

    If($roleServices){
        Foreach($service in $roleServices){
            $hshServices.Add($service.DisplayName, $service.Name)
        }
    }

return $hshServices
}

#NOTES: Updates the ncpa.cfg to respond to nrdp
Update-NCPA

If(!(Test-Path -Path "C:\Program Files (x86)\Nagios\")){
    Write-Host "No Nagios Agent Detected"
    Exit 2
}

#NOTES: Gathers services with Create-NRDPConf into hashtable.
$Services = Create-NRDPConf
$filePath = "C:\Program Files (x86)\Nagios\NCPA\etc\ncpa.cfg.d\nrdp.cfg"

#NOTES: This line with -value is required due to how PS 5.1 encodes newly created stuff. Anything other than UTF-8 will cause the NCPA services to not load. 
# If((!Test-Path -Path $filePath)){
# New-Item $filePath -type File -Value "[passive checks]`n"
# }

$nrdpFileContent = "[passive checks]`n"

#NOTES: Adds passive service line to nrdp.cfg per service grabbed with Create-NRDPConf
foreach($service in $services.GetEnumerator()){
    $name = $service.key
    #NOTES: This removed () from name. This causes issues in Nagios passive services not working properly.
    $name = $name -replace "\s*\(.*?\)", ""
    $name = $name.Trim()
    $svcname = $service.value
    $nrdpFileContent += "%HOSTNAME%| $name = services?service=$svcname&status=running`n" #| Out-File -Encoding UTF8 -FilePath $filePath -Append
}

$nrdpFileContent | Out-File -Encoding ASCII -FilePath $filePath

#NOTES: Block to restart the ncpa agent.
net stop ncpalistener
net stop ncpapassive
net start ncpalistener
net start ncpapassive