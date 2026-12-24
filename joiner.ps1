param([string]$Csv = "./joiners.csv", [Parameter(Mandatory)][string]$Domain, [switch]$WhatIf)
$log = "./evidence/joiner-$(Get-Date -Format yyyyMMdd-HHmmss).csv"
New-Item -ItemType Directory -Force ./evidence | Out-Null
$timer = [Diagnostics.Stopwatch]::StartNew()

$results = foreach ($row in Import-Csv $Csv) {
    $upn = "$($row.FirstName).$($row.LastName)@$Domain".ToLower()
    $status = "Created"; $detail = ""
    try {
        $missing = "EmployeeId","FirstName","LastName","Department","JobTitle" | Where-Object { -not $row.$_ }
        if ($missing) { throw "Missing: $($missing -join ', ')" }
        if (Get-MgUser -Filter "employeeId eq '$($row.EmployeeId)'" -ErrorAction Stop) { $status = "Skipped"; $detail = "Employee ID exists" }
        elseif ($WhatIf) { $status = "WhatIf" }
        else {
            $user = New-MgUser -ErrorAction Stop -BodyParameter @{
                accountEnabled = $true; userPrincipalName = $upn
                mailNickname = "$($row.FirstName)$($row.LastName)"
                displayName = "$($row.FirstName) $($row.LastName)"
                givenName = $row.FirstName; surname = $row.LastName
                employeeId = $row.EmployeeId; department = $row.Department
                jobTitle = $row.JobTitle; usageLocation = "US"
                passwordProfile = @{ forceChangePasswordNextSignIn = $true; password = "Aa1!" + [guid]::NewGuid() }
            }
            if ($row.ManagerUpn) {
                $mgr = Get-MgUser -UserId $row.ManagerUpn -ErrorAction Stop
                Set-MgUserManagerByRef -UserId $user.Id -ErrorAction Stop -BodyParameter @{ "@odata.id" = "https://graph.microsoft.com/v1.0/users/$($mgr.Id)" }
            }
        }
    } catch { $status = "Failed"; $detail = $_.Exception.Message }
    [pscustomobject]@{ Time = Get-Date -Format o; EmployeeId = $row.EmployeeId; Upn = $upn; Status = $status; Detail = $detail }
}
$results | Export-Csv $log -NoTypeInformation
$results | Group-Object Status | Select-Object Name, Count | Format-Table
"Finished $($results.Count) rows in $([math]::Round($timer.Elapsed.TotalSeconds,1)) seconds. Log: $log"
