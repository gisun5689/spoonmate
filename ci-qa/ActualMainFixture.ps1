# Definitions only. Invoked exclusively after the parent harness has verified
# the exact Root-reviewed manifest and a fresh GitHub-hosted windows-2025 VM.
# Never dot-source/invoke this fixture against a local desktop or user profile.
$script:firewallRules=[Collections.Generic.List[object]]::new()
$script:stockMainProcesses=[Collections.Generic.List[object]]::new()
function AssertActualMainApproval([hashtable]$Manifest) {
    Require ((@('win25','win25-vs2026') -ccontains $env:ImageOS) -and $env:SPOONMATE_RUNNER_ENVIRONMENT -ceq 'github-hosted') 'ACTUAL_MAIN_WINDOWS_2025_ONLY'
    Require ($Manifest.no_application_launch -ceq $false -and $Manifest.no_installer_auto_launch -ceq $true) 'ACTUAL_MAIN_APPROVAL_MISMATCH'
    $a=$Manifest.actual_main_fixture
    Require ($a -is [hashtable] -and $a.enabled -ceq $true -and $a.stock_baseline -ceq 'actual141' -and $a.fresh_hosted_vm_only -ceq $true -and $a.os_outbound_block_required -ceq $true) 'ACTUAL_MAIN_EXPLICIT_ROOT_APPROVAL_REQUIRED'
    Require ($a.guard_sha256 -match '^[a-f0-9]{64}$') 'ACTUAL_MAIN_GUARD_PIN_REQUIRED'
    Require ($Manifest.artifacts.actual141.tag -ceq 'v2.0.15.141' -and $Manifest.artifacts.actual141.internal_version -ceq '2.0.15141') 'ACTUAL_MAIN_STOCK_141_REQUIRED'
    $principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    Require ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) 'ACTUAL_MAIN_FIREWALL_ADMIN_REQUIRED'
    Require ((Get-Service BFE).Status -eq 'Running' -and (Get-Service MpsSvc).Status -eq 'Running') 'ACTUAL_MAIN_FIREWALL_SERVICE_UNAVAILABLE'
    Require (@(Get-NetFirewallProfile -PolicyStore ActiveStore | Where-Object Enabled -NE $true).Count -eq 0) 'ACTUAL_MAIN_FIREWALL_PROFILE_DISABLED'
    # Before the parent creates its synthetic default profile, every human
    # profile must have no SpoonMate data. Service/system profiles are excluded.
    foreach($profile in @(Get-CimInstance Win32_UserProfile | Where-Object { !$_.Special -and $_.LocalPath })) {
        foreach($name in @('spoonmate-sun-assistant','SpoonMate LITE','SpoonMate_Lite')) {
            Require (!(Test-Path -LiteralPath (Join-Path $profile.LocalPath ('AppData\Roaming\'+$name)))) 'ACTUAL_MAIN_PREEXISTING_PROFILE'
        }
    }
    Require (@(Get-CimInstance Win32_Process | Where-Object { $_.Name -in @('SpoonMate LITE.exe','SpoonMate General.exe') }).Count -eq 0) 'ACTUAL_MAIN_PREEXISTING_PRODUCT_PROCESS'
}
function SavePinnedInstalledGuard {
    $source=Join-Path $script:install 'resources\installer\SpoonMateUpdateGuard.exe'
    Require ((Test-Path -LiteralPath $source) -and (Hash $source) -ceq $script:guardPin) 'INSTALLED_READINESS_GUARD_PIN_MISMATCH'
    $target=Join-Path $script:root 'SpoonMateUpdateGuard.exe'
    if(!(Test-Path -LiteralPath $target)){ Copy-Item -LiteralPath $source -Destination $target -ErrorAction Stop }
    Require ((Hash $target) -ceq $script:guardPin) 'COPIED_READINESS_GUARD_PIN_MISMATCH'
    $script:guardExe=$target
}
function AddActualMainFirewallRule([string]$Exe) {
    Require (Under $Exe $script:root) 'FIREWALL_PROGRAM_OUTSIDE_FIXTURE'
    $name='SpoonMate-143-E2E-'+[Guid]::NewGuid().ToString('N')
    New-NetFirewallRule -Name $name -DisplayName $name -Direction Outbound -Action Block -Enabled True -Profile Any -Program $Exe -Protocol Any -RemoteAddress Any -PolicyStore PersistentStore | Out-Null
    $rule=Get-NetFirewallRule -Name $name -PolicyStore ActiveStore
    $filter=$rule | Get-NetFirewallApplicationFilter
    Require ($rule.Enabled -eq 'True' -and $rule.Direction -eq 'Outbound' -and $rule.Action -eq 'Block' -and $rule.Profile -eq 'Any') 'OS_OUTBOUND_BLOCK_NOT_ACTIVE'
    Require ([IO.Path]::GetFullPath([string]$filter.Program) -ieq [IO.Path]::GetFullPath($Exe)) 'OS_OUTBOUND_BLOCK_WRONG_PROGRAM'
    $script:firewallRules.Add([ordered]@{name=$name;program=[IO.Path]::GetFullPath($Exe)})
    $script:actualMainState.network_block_verified=$true
}
function ConfirmActualMainFirewallRule([string]$Exe) {
    $entries=@($script:firewallRules | Where-Object program -IEQ ([IO.Path]::GetFullPath($Exe)))
    Require ($entries.Count -eq 1) 'OS_OUTBOUND_BLOCK_MISSING_OR_DUPLICATE'
    $r=Get-NetFirewallRule -Name $entries[0].name -PolicyStore ActiveStore
    $f=$r | Get-NetFirewallApplicationFilter
    Require ($r.Enabled -eq 'True' -and $r.Direction -eq 'Outbound' -and $r.Action -eq 'Block' -and $r.Profile -eq 'Any' -and [IO.Path]::GetFullPath([string]$f.Program) -ieq [IO.Path]::GetFullPath($Exe)) 'OS_OUTBOUND_BLOCK_NO_LONGER_ACTIVE'
}
function RemoveActualMainFirewallRules {
    foreach($entry in $script:firewallRules) {
        # A failed owned cleanup must not briefly expose a still-live old app.
        if(@(Get-CimInstance Win32_Process | Where-Object ExecutablePath -IEQ $entry.program).Count -eq 0) {
            Remove-NetFirewallRule -Name $entry.name -ErrorAction SilentlyContinue
        }
    }
}
function InitializeActualMainNativeProbe {
    if('SpoonMateCi143.NativeWindows' -as [type]){return}
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
namespace SpoonMateCi143 {
 public static class NativeWindows {
  private delegate bool EnumProc(IntPtr h,IntPtr l);
  [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc p,IntPtr l);
  [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr h,out uint p);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] private static extern bool ShowWindow(IntPtr h,int n);
  public static long[] Handles(int process) { var a=new List<long>();EnumWindows((h,l)=>{uint p;GetWindowThreadProcessId(h,out p);if(p==process)a.Add(h.ToInt64());return true;},IntPtr.Zero);return a.ToArray(); }
  public static void HideOwned(long handle,int expected) { uint p;GetWindowThreadProcessId(new IntPtr(handle),out p);if(p!=expected)throw new InvalidOperationException("WINDOW_PID_CHANGED");ShowWindow(new IntPtr(handle),0); }
 }
}
'@
}
function StartActualOwnedProcess([string]$Exe,[string]$Arguments) {
    Require (Under $Exe $script:root) 'ACTUAL_PROCESS_OUTSIDE_FIXTURE'
    $psi=[Diagnostics.ProcessStartInfo]::new();$psi.FileName=$Exe;$psi.Arguments=$Arguments;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true;$psi.WorkingDirectory=$script:root
    $psi.Environment['TEMP']=Join-Path $script:root 'temp';$psi.Environment['TMP']=$psi.Environment['TEMP']
    foreach($name in @($psi.Environment.Keys)){if($name -match '(?i)(?:TOKEN|SECRET|PASSWORD|CREDENTIAL|AWS_ACCESS|AWS_SESSION|AZURE_CLIENT|GOOGLE_APPLICATION_CREDENTIALS)' -or $name -eq 'NODE_OPTIONS'){[void]$psi.Environment.Remove($name)}}
    $p=[Diagnostics.Process]::Start($psi);$script:owned.Add($p);$null=$p.SafeHandle
    $identity=[ordered]@{pid=$p.Id;created_utc=$p.StartTime.ToUniversalTime().ToString('o');exe=[IO.Path]::GetFullPath($Exe);sha256=Hash $Exe;process=$p}
    $script:stockMainProcesses.Add($identity);return $identity
}
function AssertActualOwnedProcess([object]$Identity) {
    $p=$Identity.process;$p.Refresh();Require (!$p.HasExited) 'ACTUAL_OWNED_MAIN_EXITED'
    Require ($p.Id -eq $Identity.pid -and $p.StartTime.ToUniversalTime().ToString('o') -ceq $Identity.created_utc -and [IO.Path]::GetFullPath($p.MainModule.FileName) -ieq $Identity.exe -and (Under $p.MainModule.FileName $script:root)) 'ACTUAL_PROCESS_IDENTITY_CHANGED'
    Require ((Hash $Identity.exe) -ceq $Identity.sha256) 'ACTUAL_RUNNING_EXE_CHANGED'
}
function GetActualWindowState([object]$Identity) {
    AssertActualOwnedProcess $Identity;InitializeActualMainNativeProbe
    $handles=@([SpoonMateCi143.NativeWindows]::Handles($Identity.pid));$visible=@($handles | Where-Object {[SpoonMateCi143.NativeWindows]::IsWindowVisible([IntPtr]$_)})
    $Identity.process.Refresh()
    [ordered]@{pid=$Identity.pid;creation_time_verified=$true;os_top_level_handle_count=$handles.Count;os_visible_window_count=$visible.Count;main_window_handle_zero=($Identity.process.MainWindowHandle -eq [IntPtr]::Zero);browser_window_object_count=$null}
}
function AssertActualMainNetworkContainment([object]$Identity) {
    AssertActualOwnedProcess $Identity;ConfirmActualMainFirewallRule $Identity.exe
    $all=@(Get-CimInstance Win32_Process);$ids=[Collections.Generic.HashSet[int]]::new();[void]$ids.Add([int]$Identity.pid)
    do{$changed=$false;foreach($p in $all){if($ids.Contains([int]$p.ParentProcessId)-and !$ids.Contains([int]$p.ProcessId)){[void]$ids.Add([int]$p.ProcessId);$changed=$true}}}while($changed)
    foreach($p in @($all|Where-Object {$ids.Contains([int]$_.ProcessId)})){Require ($p.ExecutablePath -and [IO.Path]::GetFullPath($p.ExecutablePath) -ieq $Identity.exe) 'ACTUAL_MAIN_UNEXPECTED_CHILD_EXECUTABLE'}
    $external=@(Get-NetTCPConnection -ErrorAction SilentlyContinue|Where-Object {$ids.Contains([int]$_.OwningProcess) -and $_.State -eq 'Established' -and $_.RemoteAddress -notin @('127.0.0.1','::1','0.0.0.0','::')})
    Require ($external.Count -eq 0) 'ACTUAL_MAIN_EXTERNAL_TCP_CONNECTION'
    [ordered]@{active_os_program_block=$true;worker_and_utility_exe_scope_verified=$true;observed_external_established_tcp_count=0;node_electron_request_attempts_not_claimed_zero=$true}
}
function ReadBoundedUtf8([string]$File,[long]$Maximum=2097152) {
    if(!(Test-Path -LiteralPath $File)){return ''};Require ((Get-Item -LiteralPath $File).Length -le $Maximum) 'ACTUAL_MAIN_LOG_TOO_LARGE'
    $sharing=[IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
    $stream=[IO.File]::Open($File,[IO.FileMode]::Open,[IO.FileAccess]::Read,$sharing)
    try {
        $buffer=[byte[]]::new([int]($Maximum+1));$count=0
        while($count -lt $buffer.Length){$read=$stream.Read($buffer,$count,$buffer.Length-$count);if($read -eq 0){break};$count+=$read}
        Require ($count -le $Maximum) 'ACTUAL_MAIN_LOG_TOO_LARGE'
        $text=[Text.Encoding]::UTF8.GetString($buffer,0,$count)
        if($text.Length -gt 0 -and $text[0] -eq [char]0xFEFF){return $text.Substring(1)}
        return $text
    } finally {$stream.Dispose()}
}
function GetOwnedCdpPage([object]$Identity,[int]$Port,[System.Collections.IDictionary]$Diagnostic=$null) {
    AssertActualOwnedProcess $Identity
    $listeners=@(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction Stop)
    if($null -ne $Diagnostic){$Diagnostic.listener_verified=($listeners.Count -ge 1 -and @($listeners|Where-Object {$_.OwningProcess -ne $Identity.pid -or $_.LocalAddress -notin @('127.0.0.1','::1')}).Count -eq 0)}
    Require ($listeners.Count -ge 1 -and @($listeners|Where-Object {$_.OwningProcess -ne $Identity.pid -or $_.LocalAddress -notin @('127.0.0.1','::1')}).Count -eq 0) 'CDP_LISTENER_NOT_OWNED_MAIN'
    $uri='http://127.0.0.1:'+ $Port +'/json/list'
    $client=[Net.Http.HttpClient]::new();$client.Timeout=[TimeSpan]::FromSeconds(3)
    try{$rows=($client.GetStringAsync($uri).GetAwaiter().GetResult()|ConvertFrom-Json);$page=@($rows|Where-Object url -CEQ 'spoonmate-app://bundle/index.html');if($null -ne $Diagnostic){$Diagnostic.expected_page_seen=($page.Count -eq 1);$Diagnostic.page_count=[Math]::Min(10000,@($rows).Count)};Require ($page.Count -eq 1) 'ACTUAL_MAIN_CDP_PAGE_NOT_UNIQUE'
        $u=[Uri]$page[0].webSocketDebuggerUrl;Require ($u.Scheme -ceq 'ws' -and $u.Host -ceq '127.0.0.1' -and $u.Port -eq $Port -and !$u.UserInfo -and !$u.Query) 'CDP_ENDPOINT_SCOPE_INVALID';$u
    }finally{$client.Dispose()}
}
function InvokeOwnedCdp([object]$Identity,[Uri]$Endpoint,[ValidateSet('probe','quit')][string]$Action) {
    AssertActualOwnedProcess $Identity
    Require ($Endpoint.Scheme -ceq 'ws' -and $Endpoint.Host -ceq '127.0.0.1' -and $Endpoint.Port -eq $Identity.cdp_port -and !$Endpoint.UserInfo -and !$Endpoint.Query) 'CDP_COMMAND_SCOPE_INVALID'
    $listeners=@(Get-NetTCPConnection -State Listen -LocalPort $Endpoint.Port -ErrorAction Stop)
    Require ($listeners.Count -ge 1 -and @($listeners|Where-Object {$_.OwningProcess -ne $Identity.pid -or $_.LocalAddress -notin @('127.0.0.1','::1')}).Count -eq 0) 'CDP_LISTENER_NOT_OWNED_MAIN'
    $expression=if($Action -eq 'probe'){'JSON.stringify({url:location.href,api:typeof window.electronAPI,close:typeof window.electronAPI?.closeWindow,ready:document.readyState})'}else{'(()=>{if(location.href!=="spoonmate-app://bundle/index.html"||typeof window.electronAPI?.closeWindow!=="function")throw Error("OWNED_MAIN_CLOSE_API_REQUIRED");window.electronAPI.closeWindow();return JSON.stringify({quit_requested:true,api:"window.electronAPI.closeWindow"});})()'}
    $socket=[Net.WebSockets.ClientWebSocket]::new();$cancel=[Threading.CancellationTokenSource]::new(10000)
    try{[void]$socket.ConnectAsync($Endpoint,$cancel.Token).GetAwaiter().GetResult();$body=[Text.Encoding]::UTF8.GetBytes((@{id=1;method='Runtime.evaluate';params=@{expression=$expression;returnByValue=$true;awaitPromise=$true}}|ConvertTo-Json -Depth 5 -Compress));[void]$socket.SendAsync([ArraySegment[byte]]::new($body),[Net.WebSockets.WebSocketMessageType]::Text,$true,$cancel.Token).GetAwaiter().GetResult()
        $stream=[IO.MemoryStream]::new();try{do{$buffer=[byte[]]::new(16384);$part=$socket.ReceiveAsync([ArraySegment[byte]]::new($buffer),$cancel.Token).GetAwaiter().GetResult();Require ($part.MessageType -eq [Net.WebSockets.WebSocketMessageType]::Text) 'CDP_RESPONSE_NOT_TEXT';$stream.Write($buffer,0,$part.Count);Require ($stream.Length -le 65536) 'CDP_RESPONSE_TOO_LARGE'}while(!$part.EndOfMessage);$message=[Text.Encoding]::UTF8.GetString($stream.ToArray())|ConvertFrom-Json -AsHashtable}finally{$stream.Dispose()}
        Require ($message.id -eq 1 -and !$message.ContainsKey('error') -and !$message.result.ContainsKey('exceptionDetails')) 'CDP_EVALUATION_FAILED'
        $message.result.result.value|ConvertFrom-Json -AsHashtable
    }finally{$cancel.Dispose();$socket.Dispose()}
}
function GetFreeOwnedPort {
    $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$listener.Start();try{$listener.LocalEndpoint.Port}finally{$listener.Stop()}
}
function StartStock141([hashtable]$StockPin,[string]$Name) {
    $exe=Join-Path $script:install 'SpoonMate LITE.exe';Installed $StockPin;ConfirmActualMainFirewallRule $exe
    $log=Join-Path $script:root ('stock141-'+$Name+'.log');$port=GetFreeOwnedPort
    $identity=StartActualOwnedProcess $exe ('--disable-gpu --user-data-dir="'+$script:actualDataRoot+'" --remote-debugging-port='+$port+' --enable-logging=file --log-file="'+$log+'"')
    $identity['cdp_port']=$port
    $script:actualMainState.attempted=$true;$deadline=[DateTime]::UtcNow.AddSeconds(210);$endpoint=$null;$trace=$null;$rendererReady=$false
    $startupDiagnostic=[ordered]@{loop_attempts=0;cdp_attempts=0;log_byte_count=0;log_byte_count_known=$false;log_byte_count_cap=2097153;seen_main_module_ready=$false;seen_create_services_started=$false;seen_create_services_completed=$false;seen_main_window_created=$false;max_main_module_ready_in_one_read=0;max_create_services_started_in_one_read=0;max_create_services_completed_in_one_read=0;max_main_window_created_in_one_read=0;last_cdp_code='NOT_ATTEMPTED';last_cdp_type='NONE';listener_verified=$false;expected_page_seen=$false;page_count=0;probe_expected_page=$false;probe_api_type='not-observed';probe_close_type='not-observed';probe_ready_state='not-observed'}
    while([DateTime]::UtcNow -lt $deadline){AssertActualOwnedProcess $identity;$text=ReadBoundedUtf8 $log;$trace=@($text -split '\r?\n'|ForEach-Object{try{$_|ConvertFrom-Json -AsHashtable}catch{}}|Where-Object {$_ -is [hashtable] -and $_.ContainsKey('source') -and $_.source -ceq 'spoonmate-main'})
        $startupDiagnostic.loop_attempts++
        try{if(Test-Path -LiteralPath $log){$startupDiagnostic.log_byte_count=[Math]::Min(2097153,([IO.FileInfo]::new($log)).Length);$startupDiagnostic.log_byte_count_known=$true}}catch{}
        foreach($marker in @(@('MAIN_MODULE_READY','main_module_ready'),@('CREATE_SERVICES_STARTED','create_services_started'),@('CREATE_SERVICES_COMPLETED','create_services_completed'),@('MAIN_WINDOW_CREATED','main_window_created'))){$count=@($trace|Where-Object code -CEQ $marker[0]).Count;if($count -gt 0){$startupDiagnostic['seen_'+$marker[1]]=$true};$key='max_'+$marker[1]+'_in_one_read';$startupDiagnostic[$key]=[Math]::Max([int]$startupDiagnostic[$key],$count)}
        if(@($trace|Where-Object code -CEQ 'MAIN_WINDOW_CREATED').Count -gt 0){try{
            $startupDiagnostic.cdp_attempts++;$startupDiagnostic.listener_verified=$false;$startupDiagnostic.expected_page_seen=$false
            $endpoint=GetOwnedCdpPage $identity $port $startupDiagnostic;$probe=InvokeOwnedCdp $identity $endpoint 'probe'
            if($probe -is [System.Collections.IDictionary]){if($probe.Contains('url')){$startupDiagnostic.probe_expected_page=($probe.url -ceq 'spoonmate-app://bundle/index.html')};foreach($field in @('api','close')){if($probe.Contains($field)){$value=[string]$probe[$field];$startupDiagnostic['probe_'+$field+'_type']=if($value -cin @('undefined','object','boolean','number','bigint','string','symbol','function')){$value}else{'other'}}};if($probe.Contains('ready')){$value=[string]$probe.ready;$startupDiagnostic.probe_ready_state=if($value -cin @('loading','interactive','complete')){$value}else{'other'}}}
            $startupDiagnostic.last_cdp_code='PROBE_RESPONSE';$startupDiagnostic.last_cdp_type='NONE'
            if($probe.url -ceq 'spoonmate-app://bundle/index.html' -and $probe.api -ceq 'object' -and $probe.close -ceq 'function' -and $probe.ready -ceq 'complete'){$rendererReady=$true;break}
        }catch{
            $code=[string]$_.Exception.Message;if($code -cnotin @('CDP_LISTENER_NOT_OWNED_MAIN','ACTUAL_MAIN_CDP_PAGE_NOT_UNIQUE','CDP_ENDPOINT_SCOPE_INVALID','CDP_COMMAND_SCOPE_INVALID','CDP_RESPONSE_NOT_TEXT','CDP_RESPONSE_TOO_LARGE','CDP_EVALUATION_FAILED','ACTUAL_OWNED_MAIN_EXITED','ACTUAL_PROCESS_IDENTITY_CHANGED','ACTUAL_RUNNING_EXE_CHANGED')){$code='CDP_PROBE_EXCEPTION'}
            $kind=[string]$_.Exception.GetType().FullName;if($kind -cnotin @('System.Management.Automation.MethodInvocationException','System.Management.Automation.PropertyNotFoundException','System.Management.Automation.ParameterBindingException','System.Management.Automation.RuntimeException','System.Net.Http.HttpRequestException','System.Net.WebSockets.WebSocketException','System.Threading.Tasks.TaskCanceledException','System.OperationCanceledException','System.TimeoutException','System.InvalidOperationException')){$kind='UNCLASSIFIED'}
            if($startupDiagnostic.last_cdp_code -cne $code -or $startupDiagnostic.last_cdp_type -cne $kind){try{Write-Host ('SpoonMate CI CDP wait: '+([ordered]@{attempt=$startupDiagnostic.cdp_attempts;code=$code;type=$kind}|ConvertTo-Json -Compress))}catch{}}
            $startupDiagnostic.last_cdp_code=$code;$startupDiagnostic.last_cdp_type=$kind
        }}
        Start-Sleep -Milliseconds 200
    }
    if(!($rendererReady -and $endpoint -and @($trace|Where-Object code -CEQ 'CREATE_SERVICES_COMPLETED').Count -ge 1 -and @($trace|Where-Object code -CEQ 'MAIN_WINDOW_CREATED').Count -ge 1)){try{Write-Host ('SpoonMate CI startup detail: '+($startupDiagnostic|ConvertTo-Json -Compress))}catch{}}
    Require ($rendererReady -and $endpoint -and @($trace|Where-Object code -CEQ 'CREATE_SERVICES_COMPLETED').Count -ge 1 -and @($trace|Where-Object code -CEQ 'MAIN_WINDOW_CREATED').Count -ge 1) 'ACTUAL_STOCK_MAIN_STARTUP_NOT_PROVED'
    $ready=@($trace|Where-Object code -CEQ 'MAIN_MODULE_READY');Require ($ready.Count -eq 1 -and $ready[0].context.packaged -ceq $true -and [IO.Path]::GetFullPath([string]$ready[0].context.user_data) -ieq [IO.Path]::GetFullPath($script:actualDataRoot)) 'ACTUAL_STOCK_MAIN_PROFILE_OR_PACKAGING_MISMATCH'
    $mainState=GetActualWindowState $identity;Require ($mainState.os_visible_window_count -gt 0) 'ACTUAL_MAIN_NEVER_VISIBLE'
    $network=AssertActualMainNetworkContainment $identity;$script:actualMainState.actual_main_executed=$true
    [ordered]@{identity=$identity;endpoint=$endpoint;log=$log;startup=[ordered]@{stock_exe_sha256=Hash $exe;stock_asar_sha256=Hash (Join-Path $script:install 'resources\app.asar');main_module=$true;create_services_completed=$true;main_window_created=$true;actual_packaged=$true;synthetic_userdata_verified=$true;network_os_block_verified=$true;network=$network;visible=$mainState}}
}
function RequestStockQuit([object]$Main) {
    $ack=InvokeOwnedCdp $Main.identity $Main.endpoint 'quit';Require ($ack.quit_requested -ceq $true) 'ACTUAL_MAIN_QUIT_IPC_NOT_REQUESTED'
    [ordered]@{quit_requested=$true;method='original-window.electronAPI.closeWindow-to-window:close';request_at=[DateTime]::UtcNow.ToString('o')}
}
function WaitStockExit([object]$Main,[int]$Timeout=180000) {
    Require ($Main.identity.process.WaitForExit($Timeout)) 'STOCK141_GRACEFUL_QUIT_DID_NOT_FINISH'
    Require ($Main.identity.process.ExitCode -eq 0) 'STOCK141_GRACEFUL_QUIT_NONZERO'
    Require (@(Get-CimInstance Win32_Process|Where-Object ExecutablePath -IEQ $Main.identity.exe).Count -eq 0) 'STOCK141_HELPERS_REMAIN_AFTER_QUIT'
}
function RecordActual([string]$Name,[object]$Evidence) {$script:actualMainChecks.Add([ordered]@{name=$Name;pass=$true;evidence=$Evidence})}
function RunDirectGuard([int]$Expected,[int]$TimeoutMs=3000) {
    Require ($script:guardExe -and (Hash $script:guardExe) -ceq $script:guardPin) 'DIRECT_GUARD_UNPINNED'
    $report=Join-Path $script:root ('guard-'+[Guid]::NewGuid().ToString('N')+'.json')
    $p=StartActualOwnedProcess $script:guardExe ('--mode installer --install-dir "'+$script:install+'" --report "'+$report+'" --timeout-ms '+$TimeoutMs+' --app-exe "SpoonMate LITE.exe" --app-guid "9173b77d-41dc-5074-9fb3-f247fea6b34e"')
    Require ($p.process.WaitForExit($TimeoutMs+15000)) 'DIRECT_GUARD_DID_NOT_FINISH';Require ($p.process.ExitCode -eq $Expected) 'DIRECT_GUARD_EXIT_MISMATCH'
    $r=(ReadBoundedUtf8 $report 1048576)|ConvertFrom-Json -AsHashtable
    Require ($r.protocol -ceq 'spoonmate-lite-update-readiness/1' -and $r.readiness_observation_only -ceq $true) 'DIRECT_GUARD_REPORT_CONTRACT_MISMATCH'
    Require ($r.process_termination_actions -eq 0 -and $r.window_close_actions -eq 0 -and $r.delete_actions -eq 0 -and $r.rename_actions -eq 0 -and $r.profile_reads -eq 0 -and $r.registry_writes -eq 0) 'DIRECT_GUARD_NON_OBSERVATION_ACTION'
    Require (($Expected -eq 0 -and $r.status -ceq 'ready') -or ($Expected -eq 2 -and $r.status -ceq 'busy')) 'DIRECT_GUARD_STATUS_MISMATCH'
    [ordered]@{exit_code=$p.process.ExitCode;protocol=$r.protocol;status=$r.status;elapsed_ms=$r.elapsed_ms;readiness_observation_only=$true;report_sha256=Hash $report}
}
function BeginCandidateInstaller([string]$Exe) {
    Require (Under $Exe $script:root) 'CANDIDATE_INSTALLER_OUTSIDE_FIXTURE';$script:installationAttempts++
    StartActualOwnedProcess $Exe ('/S /currentuser /D='+$script:install)
}
function WaitCandidateInstaller([object]$Installer,[int]$Expected) {
    Require ($Installer.process.WaitForExit(240000)) 'ACTUAL_INSTALLER_HANDOFF_TIMEOUT';Require ($Installer.process.ExitCode -eq $Expected) 'ACTUAL_INSTALLER_HANDOFF_EXIT_MISMATCH'
}
function SeedSyntheticActualProfile {
    $script:actualDataRoot=Join-Path $env:APPDATA 'spoonmate-sun-assistant'
    Require ((Test-Path -LiteralPath $script:actualDataRoot) -and (Hash $script:sentinel) -ceq $script:sentinelHash) 'SYNTHETIC_PROFILE_SENTINEL_MISSING'
    Require (@(Get-ChildItem -LiteralPath $script:actualDataRoot -Force|Where-Object Name -NE ([IO.Path]::GetFileName($script:sentinel))).Count -eq 0) 'ACTUAL_MAIN_PROFILE_NOT_FRESH'
    @{settings=@{owner_spoon_uid='99000001';owner_spoon_tag='ci_synthetic_owner';bot_spoon_uid='99000002';bot_spoon_tag='ci_synthetic_bot';automatic_live_detection_enabled=$false;automatic_live_join_enabled=$false;web_control_enabled=$false}}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath (Join-Path $script:actualDataRoot 'app_state.json')
    @(@{keep_record_id='ci-synthetic-keep';spoon_uid='99000003';spoon_tag='ci_synthetic_listener';spoon_nickname='CI synthetic';keep_item_name='CI synthetic item';keep_item_key='cifixture';keep_quantity=7;created_at='2026-01-01T00:00:00.000Z';updated_at='2026-01-01T00:00:00.000Z'})|ConvertTo-Json -AsArray -Depth 5|Set-Content -LiteralPath (Join-Path $script:actualDataRoot 'keep_records.json')
    $script:syntheticKeeps=(Get-Content -LiteralPath (Join-Path $script:actualDataRoot 'keep_records.json') -Raw|ConvertFrom-Json -AsHashtable)
}
function AssertSyntheticActualProfile {
    Require ((Hash $script:sentinel) -ceq $script:sentinelHash) 'ACTUAL_MAIN_CHANGED_SENTINEL'
    $keep=@(Get-Content -LiteralPath (Join-Path $script:actualDataRoot 'keep_records.json') -Raw|ConvertFrom-Json -AsHashtable)
    Require ($keep.Count -eq 1 -and $keep[0].keep_record_id -ceq 'ci-synthetic-keep' -and $keep[0].keep_quantity -eq 7 -and $keep[0].spoon_uid -ceq '99000003') 'ACTUAL_MAIN_CHANGED_SYNTHETIC_KEEP'
    Require (!(Test-Path -LiteralPath (Join-Path $script:actualDataRoot 'secure\owner_spoon_auth_token.bin')) -and !(Test-Path -LiteralPath (Join-Path $script:actualDataRoot 'secure\bot_spoon_auth_token.bin'))) 'ACTUAL_MAIN_UNEXPECTED_LOGIN_CREDENTIAL'
}
function InvokeActualMainScenarios([string]$StockInstaller,[hashtable]$StockPin,[string]$CandidateInstaller,[hashtable]$CandidatePin) {
    SeedSyntheticActualProfile
    RunFixture $StockInstaller ('/S /currentuser /D='+$script:install) 0|Out-Null;Installed $StockPin
    $exe=Join-Path $script:install 'SpoonMate LITE.exe';AddActualMainFirewallRule $exe
    $main=StartStock141 $StockPin 'running';RecordActual 'stock141-visible-startup-original-bytes-offline' $main.startup
    $before=FileManifest;$guard=RunDirectGuard 2;AssertActualOwnedProcess $main.identity;Require ($before -ceq (FileManifest)) 'VISIBLE_GUARD_CHANGED_OLD_PAYLOAD'
    RecordActual 'stock141-running-direct-guard-holds-without-kill' @{guard=$guard;old_pid_alive=$true;payload_unchanged=$true;quit_requested=$false;guard_kill_count=0}
    foreach($h in @([SpoonMateCi143.NativeWindows]::Handles($main.identity.pid))){[SpoonMateCi143.NativeWindows]::HideOwned($h,$main.identity.pid)}
    $hidden=GetActualWindowState $main.identity;Require ($hidden.os_visible_window_count -eq 0 -and $hidden.main_window_handle_zero) 'ACTUAL_MAIN_NOT_HIDDEN'
    $guard=RunDirectGuard 2;AssertActualOwnedProcess $main.identity;Require ($before -ceq (FileManifest)) 'HIDDEN_GUARD_CHANGED_OLD_PAYLOAD'
    RecordActual 'stock141-hidden-direct-guard-holds-without-kill' @{guard=$guard;windows=$hidden;old_pid_alive=$true;payload_unchanged=$true;guard_kill_count=0;browser_window_objects_destroyed=$false}
    $installer=BeginCandidateInstaller $CandidateInstaller;WaitCandidateInstaller $installer 2
    AssertActualOwnedProcess $main.identity;Require ($before -ceq (FileManifest)) 'INSTALLER_TIMEOUT_CHANGED_STOCK_PAYLOAD';Installed $StockPin;AssertSyntheticActualProfile
    RecordActual 'stock141-hidden-installer-timeout-preserves-old-payload' @{exit_code=2;old_pid_alive=$true;payload_unchanged=$true;registry_version=$StockPin.internal_version;quit_requested=$false;application_refused_quit=$false;meaning='No quit request was made; the guard waited and held safely.';guard_kill_count=0}
    $quit=RequestStockQuit $main;WaitStockExit $main;RunFixture $CandidateInstaller ('/S /currentuser /D='+$script:install) 0|Out-Null;Installed $CandidatePin;AssertSyntheticActualProfile
    RecordActual 'stock141-original-ipc-quit-then-upgrade' @{quit=$quit;actual_before_quit_completed=$true;old_main_exit_code=0;installer_exit_code=0;synthetic_keep_quantity=7;stock_bytes_pinned=$true}
    UninstallFixture
    RunFixture $StockInstaller ('/S /currentuser /D='+$script:install) 0|Out-Null;Installed $StockPin;ConfirmActualMainFirewallRule $exe
    $second=StartStock141 $StockPin 'handoff';$before=FileManifest;$installer=BeginCandidateInstaller $CandidateInstaller
    Start-Sleep -Milliseconds 1500;AssertActualOwnedProcess $second.identity;Require (!$installer.process.HasExited) 'INSTALLER_DID_NOT_WAIT_FOR_RUNNING_MAIN';Require ($before -ceq (FileManifest)) 'INSTALLER_CHANGED_PAYLOAD_BEFORE_MAIN_QUIT'
    $quit=RequestStockQuit $second;WaitStockExit $second;WaitCandidateInstaller $installer 0;Installed $CandidatePin;AssertSyntheticActualProfile
    RecordActual 'stock141-exiting-handoff-waits-for-real-exit' @{installer_waited_while_old_main_alive=$true;old_payload_unchanged_before_quit=$true;quit=$quit;old_main_exit_code=0;installer_exit_code=0;guard_kill_count=0}
    UninstallFixture
    RunFixture $StockInstaller ('/S /currentuser /D='+$script:install) 0|Out-Null;Installed $StockPin
    $outside=Join-Path $script:root 'outside-control';New-Item -ItemType Directory -Path $outside|Out-Null
    $node=(Get-Command node.exe -ErrorAction Stop).Source;$controlExe=Join-Path $outside 'SpoonMate General.exe';Copy-Item -LiteralPath $node -Destination $controlExe;Require ((Hash $node) -ceq (Hash $controlExe)) 'OUTSIDE_CONTROL_COPY_MISMATCH'
    AddActualMainFirewallRule $controlExe;$control=StartActualOwnedProcess $controlExe '-e "setInterval(()=>{},1000)"';$before=FileManifest
    $lock=[IO.File]::Open((Join-Path $script:install 'resources\app.asar'),[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
    try{$guard=RunDirectGuard 2;AssertActualOwnedProcess $control;Require ($before -ceq (FileManifest)) 'THIRD_PARTY_LOCK_CHANGED_PAYLOAD'}finally{$lock.Dispose()}
    $ready=RunDirectGuard 0;AssertActualOwnedProcess $control;RunFixture $CandidateInstaller ('/S /currentuser /D='+$script:install) 0|Out-Null;Installed $CandidatePin;AssertActualOwnedProcess $control;AssertSyntheticActualProfile
    RecordActual 'third-party-lock-and-outside-General-control-preserved' @{locked_guard=$guard;released_guard=$ready;outside_named_control_alive=$true;outside_control_is_product_main=$false;installer_exit_code=0;guard_kill_count=0;synthetic_keep_quantity=7}
    UninstallFixture
}
