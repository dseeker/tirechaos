param([Parameter(Mandatory=$true)][string]$Package,[Parameter(Mandatory=$true)][string]$Raw,[Parameter(Mandatory=$true)][ValidateSet('stock','preview')][string]$Arm)
$ErrorActionPreference='Stop'
$Root=(Resolve-Path $Package).Path
New-Item -ItemType Directory -Force $Raw | Out-Null
$Raw=(Resolve-Path $Raw).Path
$Meta=Get-Content (Join-Path $Root 'preview-profile.json') -Raw | ConvertFrom-Json
foreach($Manifest in @('EXPORT-ORIGINALS.sha256','PACKAGE-SHA256SUMS.txt')){
    foreach($Line in Get-Content (Join-Path $Root $Manifest)){
        if($Line -notmatch '^([0-9a-f]{64})  (.+)$'){throw "Invalid package manifest $Manifest"}
        $Digest=$Matches[1];$Relative=$Matches[2]
        if([IO.Path]::IsPathRooted($Relative) -or $Relative.Split('/') -contains '..'){throw 'Invalid package-relative path'}
        $File=Join-Path $Root $Relative
        if(-not (Test-Path $File -PathType Leaf) -or (Get-FileHash $File -Algorithm SHA256).Hash.ToLowerInvariant() -ne $Digest){throw "Exact package checksum failed $Relative"}
    }
}
if($Meta.source -notmatch '^[0-9a-f]{40}$' -or $Meta.user_data_dir -ne ('TireChaos-Dingle-C-'+$Meta.source.Substring(0,12))){throw 'Wrong immutable profile'}
$LaunchPreview=Get-Content (Join-Path $Root 'Launch Dingle C Preview.cmd') -Raw
$LaunchStock=Get-Content (Join-Path $Root 'Launch Stock Comparison.cmd') -Raw
$Prefix='start "" /D "%~dp0" "%~dp0TireChaos.exe" -- '
if($LaunchPreview.Trim().Split([char]10)[-1].Trim() -ne ($Prefix+($Meta.flags -join ' ')) -or $LaunchStock.Trim().Split([char]10)[-1].Trim() -ne ($Prefix+($Meta.comparison_flags -join ' '))){throw 'Double-click launch profile bytes mismatch'}
if((Get-Content (Join-Path $Root 'override.cfg') -Raw) -notmatch [regex]::Escape('config/custom_user_dir_name="'+$Meta.user_data_dir+'"')){throw 'Wrong actual isolated package override'}
$Normal=Join-Path $env:APPDATA 'Godot\app_userdata\Tire Chaos- Reforged'
$Isolated=Join-Path $env:APPDATA $Meta.user_data_dir
if(Test-Path $Isolated){throw 'Expected fresh isolated runner profile'}
$Canary=Join-Path $Normal 'descent_career_v2.cfg'
if(Test-Path $Canary){throw 'Refuse modifying pre-existing normal user file'}
New-Item -ItemType Directory -Force $Normal | Out-Null
$CanaryText="[meta]`nversion=2`n[legacy]`nfurthest_stage=4`n"
[IO.File]::WriteAllText($Canary,$CanaryText)
$CanarySha=(Get-FileHash $Canary -Algorithm SHA256).Hash
$Results=@()
try {
    foreach($CurrentArm in @($Arm)){
        $Arm=$CurrentArm
        $Flags=if($Arm -eq 'preview'){@($Meta.flags)}else{@($Meta.comparison_flags)}
        $Trace="windows-smoke-$Arm.jsonl"
        $Args=@('--headless','--quit-after','20','--')+@($Flags)+@("--trace=user://$Trace")
        $Stdout=Join-Path $Raw "$Arm.stdout.log";$Stderr=Join-Path $Raw "$Arm.stderr.log"
        $Exe=Join-Path $Root 'TireChaos.exe'
        $Process=Start-Process -FilePath $Exe -ArgumentList $Args -WorkingDirectory $Root -NoNewWindow -PassThru -RedirectStandardOutput $Stdout -RedirectStandardError $Stderr
        if(-not $Process.WaitForExit(1200000)){Stop-Process -Id $Process.Id -Force;throw "$Arm native smoke timed out"}
        $Process.Refresh()
        if($Process.ExitCode -ne 0){throw "$Arm native smoke exit $($Process.ExitCode)"}
        $Expected=Join-Path $Isolated $Trace
        if(-not (Test-Path $Expected)){throw "$Arm trace did not resolve in actual isolated user:// profile"}
        if(Test-Path (Join-Path $Normal $Trace)){throw "$Arm incorrectly used normal profile"}
        if((Get-FileHash $Canary -Algorithm SHA256).Hash -ne $CanarySha){throw "$Arm changed normal synthetic career canary"}
        Copy-Item $Expected (Join-Path $Raw $Trace)
        $Rows=@(Get-Content $Expected | ForEach-Object {$_ | ConvertFrom-Json})
        $Session=@($Rows | Where-Object {$_.event -eq 'session_start'})
        $Stage=@($Rows | Where-Object {$_.event -eq 'stage_loaded'})
        if($Session.Count -ne 1 -or $Stage.Count -ne 1 -or $Stage[0].data.biome -ne 0 -or $Stage[0].data.targets -le 0){throw "$Arm did not reach actual normal Irish career stage"}
        $Dingle=@($Rows | Where-Object {$_.event -eq 'irish_actual_dingle_targets'})
        $Damping=@($Rows | Where-Object {$_.event -eq 'irish_dingle_tire_damping'})
        $Ring=@($Rows | Where-Object {$_.event -eq 'route_ring_layout'})
        if($Arm -eq 'preview'){
            if($Dingle.Count -ne 1 -or $Damping.Count -ne 1 -or $Ring.Count -ne 1 -or -not $Dingle[0].data.active -or -not $Dingle[0].data.actual_crest -or -not $Dingle[0].data.no_trajectory_input){throw 'Actual exported C source/crest/damping unavailable'}
            $C=$Dingle[0].data
            if($C.actual_target_count -ne 169 -or $C.actual_wildlife_count -ne 56 -or $C.actual_crest_launch.source_height_sha -ne '5cad70471c6d1da4d924805bfae7027d83ce077fecb9d624241742b257f77440' -or $C.actual_crest_launch.source_class_sha -ne '5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646' -or $C.source_polygon_raw_sha256 -ne 'daf0255ddb088284dedb18688f401cb177918297bdcc2983649dd0cbd26aa11a' -or $C.actual_crest_launch.origin_world_m[0] -ne -10 -or $C.actual_crest_launch.origin_world_m[1] -ne -210 -or $C.actual_crest_launch.base_yaw_deg -ne -15 -or @($C.rejected).Count -ne 0){throw 'Actual exported C source identity/placement mismatch'}
            if(-not $Ring[0].data.actual_dingle_c -or $Ring[0].data.ground -ne 3 -or $Ring[0].data.ramp -or $Stage[0].data.targets -ne 169 -or $Stage[0].data.grazers -ne 56){throw 'Actual exported C source target and ring budget mismatch'}
        } else {
            if($Dingle.Count -ne 0 -or $Damping.Count -ne 0 -or @($Ring | Where-Object {$_.data.actual_dingle_c}).Count -ne 0){throw 'Stock launch unexpectedly enabled C source'}
        }
        $Errors=Get-Content $Stderr -Raw
        if(($Errors+"
"+(Get-Content $Stdout -Raw)) -match 'SCRIPT ERROR:|Shader compilation failed|Parse Error:|Compile Error:'){throw "$Arm actual source runtime error"}
        $ActualC=if($Arm -eq "preview"){$Dingle[0].data}else{$null}
        $Results+=@{arm=$Arm;actual_trace=$Trace;actual_trace_sha=(Get-FileHash $Expected -Algorithm SHA256).Hash;actual_stage=$Stage[0].data;actual_dingle_targets=$Dingle.Count;actual_dingle_damping=$Damping.Count;actual_c_source=$ActualC;launcher_profile_verified=$true;normal_save_canary_unchanged=$true;physical_gpu_validated=$false}
    }
    @{source=$Meta.source;tree=$Meta.tree;actual_windows=$true;isolated_profile=$Meta.user_data_dir;arms=$Results;normal_save_canary_sha=$CanarySha;public_release=$false} | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $Raw 'windows-smoke.json')
} finally {
    # Only the test canary is removed; never delete existing user data.
    if((Test-Path $Canary) -and (Get-FileHash $Canary -Algorithm SHA256).Hash -eq $CanarySha){Remove-Item $Canary}
}

