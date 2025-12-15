<#NOTES: HTP-BUSINESSHOURS SETUP
    'host_name' = 'HTP-BUSINESSHOURS'
    'name' = 'HTP-BUSINESSHOURS'
    'alias' = 'Business hour alerts'
    'display_name' = 'HTP-BUSINESSHOURS'
    'check_command' = 'check_ping!3000,80%!5000,100%'
    'check_interval' = '1'
    'retry_interval' = '1'
    'max_check_attempts' = '5'
    'check_period' = '24x7'
    'flap_detection_enabled' = 0
    'contacts' = 'opsgenie-bushrs'
    'notification_interval' = '15'
    'notificate_options' = 'c,r,s'
    'notification_period' = 'businesshours'
    'hostgroups' = 'Windows Servers,Business Hours'
    'icon_image' = 'win_server.png'
    'statusmap_image' = 'win_server.png'
    'register' = 0
    'force' = 1
#>
<#NOTES: HTP-24x7 SETUP
    'host_name' = 'HTP-24x7'
    'name' = 'HTP-24x7'
    'alias' = '24x7 alerts'
    'display_name' = 'HTP-24x7'
    'check_command' = 'check_ping!3000,80%!5000,100%'
    'check_interval' = '1'
    'retry_interval' = '1'
    'max_check_attempts' = '5'
    'check_period' = '24x7'
    'flap_detection_enabled' = 0
    'contacts' = 'opsgenie'
    'notification_interval' = '15'
    'notificate_options' = 'c,r,s'
    'notification_period' = 'businesshours'
    'hostgroups' = 'Windows Servers,24x7 Alerts'
    'icon_image' = 'win_server.png'
    'statusmap_image' = 'win_server.png'
    'register' = 0
    'force' = 1
#>
<#NOTES: HTP-NONEHOURS SETUP
    'host_name' = 'HTP-NONEHOURS'
    'name' = 'HTP-NONEHOURS'
    'alias' = 'None hour alerts'
    'display_name' = 'HTP-NONEHOURS'
    'check_command' = 'check_ping!3000,80%!5000,100%'
    'check_interval' = '1'
    'retry_interval' = '1'
    'max_check_attempts' = '5'
    'check_period' = '24x7'
    'flap_detection_enabled' = 0
    'contacts' = 'nagiosadmin'
    'notification_interval' = '15'
    'notificate_options' = 'c,r,s'
    'notification_period' = '24x7'
    'hostgroups' = 'Windows Servers,None Alerts'
    'icon_image' = 'win_server.png'
    'statusmap_image' = 'win_server.png'
    'register' = 0
    'force' = 1
#>
<#NOTES: STP-BUSINESS hours SETUP
    define service {
        name                            STP-BUSINESS
        max_check_attempts              10
        check_interval                  1
        retry_interval                  1
        check_period                    24x7
        flap_detection_enabled          0
        notification_interval           15
        notification_period             businesshours
        contacts                        opsgenie-bushrs
        register                        0
    }
#>
<#NOTES: STP-24x7 hours SETUP
    define service {
        name                            STP-24x7
        max_check_attempts              10
        check_interval                  1
        retry_interval                  1
        check_period                    24x7
        flap_detection_enabled          0
        notification_interval           15
        notification_period             24x7
        contacts                        opsgenie
        register                        0
    }
#>
<#NOTES: STP-NONE hours SETUP
    define service {
        name                            STP-NONE
        max_check_attempts              10
        check_interval                  1
        retry_interval                  1
        check_period                    24x7
        flap_detection_enabled          0
        notification_interval           15
        notification_period             24x7
        contacts                        nagiosadmin
        register                        0
    }
#>


#NOTES: Basic IP grab function
Function Get-IPAddress($server){
    $addressinfo = Test-Connection -TargetName $server -Count 1

    $ipaddress = ($addressinfo.Address).IPAddressToString
    return $ipaddress
}

#NOTES: Nagios-specific Jira Ticket creation.
Function Send-NagiosJira($jsonpayload){
    #BLOCK: These credentials are specific to CP-TERRAFORM01's directories/creds
    <# Auth block left out on purpose #>
    
    $jiraURL = 'api info'
    
    $Headers = @{"Authorization" = "Basic "+[System.Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes(($creds.UserName+":"+[System.Runtime.InteropServices.marshal]::PtrToStringAuto([System.Runtime.InteropServices.marshal]::SecureStringToBSTR($creds.Password)) )))}
    $Headers.add("Content-Type","application/json")
    $Headers.add("Accept","application/json")
    
    Invoke-RestMethod -Uri $jiraURL -Method POST -Headers $Headers -Body $jsonpayload
}

#NOTES: Nagios specific functions below
Function Find-NagiosHost($server){
    $strServer = $server.ToUpper()
    $urlNService = "https://nagiosserver/nagiosxi/api/v1/objects/host?apikey="
    $apikey = $key
    $paramHost = "&host_name="
    $paramApply = "&applyconfig=1"

    $url = $urlNService + $apikey + $paramHost + $strServer + $paramApply

    $response = Invoke-RestMethod "$url" -Method GET

    If($response.recordcount -eq 0){
        $strServer | Add-Content "C:\temp\nonagioshost.log"
    }
    Elseif($response.recordcount -eq 1){
        $strServer | Add-Content "C:\temp\nagioshost.log"
    }
    Elseif($response.recordcount -ge 2){
        Write-Host "Woah! $strServer has multiple host entries in Nagios!?"
    }
}

Function Remove-NagiosHost($server){
    $function = "Delete_Host"
    $strServer = $server.ToUpper()
    $urlNService = "https://nagiosserver/nagiosxi/api/v1/objects/host?apikey="
    $apikey = $key
    $paramHost = "&host_name="
    $paramApply = "&applyconfig=1"

    $url = $urlNService + $apikey + $paramHost + $strServer + $paramApply

    $response = Invoke-RestMethod "$url" -Method GET

    If($response.recordcount -eq 1){
        $delurl = "https://nagiosserver/nagiosxi/api/v1/config/host/${strserver}?apikey=${key}&applyconfig=1"
        Write-Host "Removing $server..."
        $delresponse = Invoke-RestMethod "$delurl" -Method DELETE
    }
    elseif($response.recordcount -eq 0){
        Write-Host "$server doesn't exist in Nagios"
        pause
    }
    else{
        Write-Host "A weird number returned"
    }
    return $delresponse,$function
}

Function Deploy-NagiosHost{
    Param(
        [Parameter(Mandatory)]
        [Alias("host")]
        [string[]]
        $server,
        [Parameter(Mandatory)]
        [Alias("address")]
        $ip,
        [Parameter(Mandatory)]
        [Alias("alert")]
        $sched
    )

    $strServer = $server.ToUpper()
    $function = "Host Deployment"
    $url = "https://nagiosserver/nagiosxi/api/v1/config/host?apikey=${key}&applyconfig=1"

    Switch ($sched){
        "BIZ"{
            $body = @{
            'host_name' = "$strServer"
            'address' = "$ip"
            'use' = 'HTP-BUSINESSHOURS'
            'register' = 1
            'force' = 1
            }
        }
        "24X7"{
            $body = @{
                'host_name' = "$strServer"
                'address' = "$ip"
                'use' = 'HTP-24x7'
                'register' = 1
                'force' = 1
                }
        }
        "NONE"{
            $body = @{
                'host_name' = "$strServer"
                'address' = "$ip"
                'use' = 'HTP-NONE'
                'register' = 1
                'force' = 1
                }
        }
        Default{
            Write-Error -Message "Error: Invalid input values. Must use: BIZ - 24X7 - NONE"
            exit
        }
    }

    $response = Invoke-RestMethod "$url" -Method POST -Body $body
    
    #NOTES: Check if success here.
    If(Get-Member -InputObject $response -Name "success" -Membertype NoteProperty){
        $response = "- success"
    }
    else{
        $response = "- potential failure"
    }

    return $function,$response
}

Function Deploy-NagiosCPU{
    Param(
    [Parameter(Mandatory)]
    [Alias("host")]
    [string[]]
    $server,
    [Parameter(Mandatory)]
    [Alias("alert")]
    $sched
)
    #NOTES: #HEY: THIS IS FOR BIZ CPU
    $strServer = $server.ToUpper()
    $function = "CPU Deployment"
    $url = "https://nagiosserver/nagiosxi/api/v1/config/service?apikey=${key}&applyconfig=1"

    Switch ($sched){
        "BIZ"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = 'CPU Use Service'
                'check_command' = "check_xi_ncpa!-t `$USER6$ -P 5693 -M cpu/percent -w '80' -c '90' -q aggregate=avg!!!!!!!"
                'use' = 'STP-BUSINESS'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        "24X7"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = 'CPU Use Service'
                'check_command' = "check_xi_ncpa!-t `$USER6$ -P 5693 -M cpu/percent -w '80' -c '90' -q aggregate=avg!!!!!!!"
                'use' = 'STP-24x7'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        "NONE"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = 'CPU Use Service'
                'check_command' = "check_xi_ncpa!-t `$USER6$ -P 5693 -M cpu/percent -w '80' -c '90' -q aggregate=avg!!!!!!!"
                'use' = 'STP-NONE'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        Default{
            Write-Error -Message "Error: Invalid input values. Must use: BIZ - 24X7 - NONE"
            exit
        }
    }

    $response = Invoke-RestMethod "$url" -Method POST -Body $body

    #NOTES: Check if success here.
    If(Get-Member -InputObject $response -Name "success" -Membertype NoteProperty){
        $response = "- success"
    }
    else{
        $response = "- potential failure"
    }

    return $function,$response
}

Function Deploy-NagiosMEM{
    Param(
    [Parameter(Mandatory)]
    [Alias("host")]
    [string[]]
    $server,
    [Parameter(Mandatory)]
    [Alias("alert")]
    $sched
    )
    
    #NOTES: #HEY: THIS IS FOR BIZ MEM
    $strServer = $server.ToUpper()
    $function = "MEM Deployment"
    $url = "https://nagiosserver/nagiosxi/api/v1/config/service?apikey=${key}&applyconfig=1"
    

    Switch ($sched){
        "BIZ"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = 'MEM Use Service'
                'check_command' = "check_xi_ncpa!-t `$USER6$ -P 5693 -M memory/virtual -u 'Gi' -w '80' -c '90'!!!!!!!!!!!!!!"
                'use' = 'STP-BUSINESS'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        "24X7"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = 'MEM Use Service'
                'check_command' = "check_xi_ncpa!-t `$USER6$ -P 5693 -M memory/virtual -u 'Gi' -w '80' -c '90'!!!!!!!!!!!!!!"
                'use' = 'STP-24x7'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        "NONE"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = 'MEM Use Service'
                'check_command' = "check_xi_ncpa!-t `$USER6$ -P 5693 -M memory/virtual -u 'Gi' -w '80' -c '90'!!!!!!!!!!!!!!"
                'use' = 'STP-NONE'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        Default{
            Write-Error -Message "Error: Invalid input values. Must use: BIZ - 24X7 - NONE"
            exit
        }
    }

    $response = Invoke-RestMethod "$url" -Method POST -Body $body
    
    #NOTES: Check if success here.
    If(Get-Member -InputObject $response -Name "success" -Membertype NoteProperty){
        $response = "- success"
    }
    else{
        $response = "- potential failure"
    }

    return $function,$response
}

Function Deploy-NagiosDISK{
    Param(
    [Parameter(Mandatory)]
    [Alias("host")]
    [string[]]
    $server,
    [Parameter(Mandatory)]
    [Alias("disk")]
    $drive,
    [Parameter(Mandatory)]
    [Alias("alert")]
    $sched
    )
    
    #NOTES: #HEY: THIS IS FOR BIZ DISK
    $strServer = $server.ToUpper()
    $function = "DISK ($($drive): ) Deployment"
    $url = "https://nagiosserver/nagiosxi/api/v1/config/service?apikey=${key}&applyconfig=1"
    
    Switch ($sched){
        "BIZ"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = "${drive}: Free Disk Space"
                'check_command' = "check_ncpa!-t `$USER6$ -P 5693  -M 'disk/logical/${drive}:|/free' --warning 10: --critical 5: -u G"
                'use' = 'STP-BUSINESS'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        "24X7"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = "${drive}: Free Disk Space"
                'check_command' = "check_ncpa!-t `$USER6$ -P 5693  -M 'disk/logical/${drive}:|/free' --warning 10: --critical 5: -u G"
                'use' = 'STP-24x7'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        "NONE"{
            $body = @{
                'host_name' = "$strServer"
                'service_description' = "${drive}: Free Disk Space"
                'check_command' = "check_ncpa!-t `$USER6$ -P 5693  -M 'disk/logical/${drive}:|/free' --warning 10: --critical 5: -u G"
                'use' = 'STP-NONE'
                'notification_options' = 'c,r,s,'
                'register' = 1
                'force' = 1
            }
        }
        Default{
            Write-Error -Message "Error: Invalid input values. Must use: BIZ - 24X7 - NONE"
            exit
        }
    }

    $response = Invoke-RestMethod "$url" -Method POST -Body $body
    
    #NOTES: Check if success here.
    If(Get-Member -InputObject $response -Name "success" -Membertype NoteProperty){
        $response = "- success"
    }
    else{
        $response = "- potential failure"
    }

    return $function,$response
}

Function Enter-NagiosConfig{
    $url = "https://nagiosserver/nagiosxi/api/v1/system/applyconfig?apikey=${key}"
$response = Invoke-RestMethod "$url" -Method POST
return $response
}

Function Deploy-NagiosMonitors($server, $ip, $sched){
    $hshNagiosResult = @{}

    $funHOST,$resHOST = Deploy-NagiosHost -host $server -address $ip -alert $sched
    $funCPU,$resCPU = Deploy-NagiosCPU -host $server -alert $sched
    $funMEM,$resMEM = Deploy-NagiosMem -host $server -alert $sched
    $funDISK,$resDISK = Deploy-NagiosDISK -host $server -disk "C" -alert $sched

    $hshNagiosResult.Add(($server), @{})
    $hshNagiosResult.$server.Add($funHOST,$resHOST)
    $hshNagiosResult.$server.Add($funCPU,$resCPU)
    $hshNagiosResult.$server.Add($funMEM,$resMEM)
    $hshNagiosResult.$server.Add($funDISK,$resDISK)

    $NagiosOutput = $hshNagiosResult."${server}".GetEnumerator() | Format-Table -HideTableHeaders | Out-String

    $payload = @{
        fields = @{
            summary="Nagios Monitors Deployed for $server"
            description="Nagios monitors were deployed for $server and the results are below. Please escalate this ticket to Infrastructure for review. `n
            Status Below `n
            $NagiosOutput
            `n
            "
            project=@{
                key="TS"
            }
            issuetype=@{
                name="Task"
            }
        }
    }
    $pay = $payload | ConvertTo-Json
    Send-NagiosJira $pay
}
