Import-Module Webadministration

Function Update-Cert{
#Log Variable
$logfile = "C:\admin\$(Get-Date -Format "yyMMdd-HHmmss").log"
#Addon Functions Below
Function dateStamp{
      Get-Date -Format "yyMMdd-HHmmss"
    }
Function WriteLog ([String]$wlSeverity, [String]$wlMessage){
    <#
    .PARAMETER wlSeverity
    Valid Severity Status Codes are:
    [INF] - Informational
    [WRN] - Something bad happened, we can continue, and the user should be fine.
    [ERR] - Something bad happened, we can continue, but the user was not created.
    [FTL] - Something really bad happened, we cannot continue.
    
    .PARAMETER wlMessage
    Quote-enclosed string that will be written verbatim to the log.
    #>
      "$(dateStamp) --- $wlSeverity --- $wlMessage" | Out-File $logFile -Append
}

#Copying down original binding info before we do any changes
$logBinding = Get-WebBinding -Protocol https | Where-Object {$_.bindinginformation -match "\.domain\.com"}
$logBinding | Out-File $logfile

#HEY: Bread and butter. This grabs all of our information we'll be using and exports to a CSV. The match for "" is for binding info that is completely blank(ew)
    $siteInfo = Get-WebBinding -Protocol https | Where-Object {$_.bindinginformation -match "\.domain\.com" -or $_.bindinginformation -match "" } | ForEach-Object{
    #Regex statement to isolate site name
    $siteName = $_.ItemXPath -replace '(?:.*?)name=''([^'']*)(?:.*)', '$1'
    #An array with 3 entries: [0]<ip> [1]https [2]domain name split by the ':' as a delimiter
    $array = $_.bindinginformation -Split ':'
    New-Object psobject -Property @{
        Name = $siteName
        IP = $array[0]
        FQDN = $array[2]
    }
} 
#Parameter NoTypeInformation removes the #TYPE System.Management.Automation.PSCustomObject from first field so it's parsed happily.
$siteInfo | Export-Csv -NoTypeInformation "C:\admin\iis.csv" -Force

#$siteCSV = Import-CSV -Path "C:\temp\iis.csv"

#Remove all site bindings first - Ran into issue where if it's duplicated it will screw up the script
#TODO: maybe a function in future? TODO:
ForEach($site in $siteInfo){
    $siteFQDN = $site.FQDN.Trim()
    $siteName = $site.Name.Trim()

    #Remove WebBinding
    try{
        WriteLog [INF] "Beginning removal of all old bindings in IIS..."
        WriteLog [INF] "Removing old binding for $siteFQDN..."
    
        Get-WebBinding -Name $siteName -Protocol https | Remove-WebBinding -Protocol https
    }
    catch{
        WriteLog [ERR] "Failed to Remove-WebBinding at $siteFQDN"
        exit
    }
}

#Begin rebinding
ForEach($site in $siteInfo){
    $siteIP = $site.IP.Trim()
    $siteFQDN = $site.FQDN.Trim()
    $siteName = $site.Name.Trim()

    #HEY: Start of configuration changes
    try{
    #Variables for new cert checks.
    $newCert = Get-ChildItem -Path Cert:\LocalMachine\My | Where-Object {$_.thumbprint -eq "certhumbprint"}
    #Cert logging
        WriteLog [INFO] "Certstore output with new cert..."
        Writelog [INFO] $newcert
        if($null -eq $newCert){
            WriteLog [ERR] "The script was unable to locate the certificate by its thumbprint. Something went wrong."
        }
    $thumbPrint = $newCert | Select-Object -ExpandProperty Thumbprint
    #HEY:Replace the cert - It is necessary to remove the IIS:\SslBindings\$siteIP!443 (Old cert) item before installing the new one. Otherwise you'll get an error it already exists.
    Remove-Item -Path IIS:\SslBindings\$siteIP!443
    #HEY:Now we can safely add it. 
    Get-Item -Path "cert:\localmachine\my\$thumbPrint" | New-Item -Path IIS:\SslBindings\$siteIP!443
    New-WebBinding -Name $siteName -Protocol https -Port 443 -Host $siteFQDN -IPAddress $siteIP -SslFlags 0
    }
    catch{
        WriteLog [ERR] "Something failed during the New-WebBinding process"
        WriteLog [ERR] $_
    }
}
}
Update-Cert

<# TODO: HEY: NOTES: 
Create C:\Admin\Certificate directory
IIS Refresh

systemctl an



#>

