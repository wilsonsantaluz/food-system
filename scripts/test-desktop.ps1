param([switch]$Security)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class DesktopProbe {
  public delegate bool EnumProc(IntPtr hwnd, IntPtr data);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc callback, IntPtr data);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hwnd, StringBuilder text, int count);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr hwnd, StringBuilder text, int count);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp);
  [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageW")] public static extern IntPtr TextMessage(IntPtr hwnd, uint msg, IntPtr wp, StringBuilder text);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT rect);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr dc, uint flags);
  [DllImport("user32.dll")] public static extern bool IsWindowEnabled(IntPtr hwnd);
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
  [DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr hwnd);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
  [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
  [DllImport("kernel32.dll")] static extern IntPtr VirtualAllocEx(IntPtr process, IntPtr address, UIntPtr size, uint type, uint protect);
  [DllImport("kernel32.dll")] static extern bool VirtualFreeEx(IntPtr process, IntPtr address, UIntPtr size, uint type);
  [DllImport("kernel32.dll")] static extern bool ReadProcessMemory(IntPtr process, IntPtr address, byte[] bytes, UIntPtr size, out UIntPtr read);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int command);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int w, int h, uint flags);
  public static IntPtr Find(IntPtr root, string value, bool byClass) {
    IntPtr found = IntPtr.Zero;
    EnumChildWindows(root, (h,d) => {
      var b = new StringBuilder(1024);
      if (byClass) GetClassName(h,b,b.Capacity); else GetWindowText(h,b,b.Capacity);
      if (b.ToString() == value) { found=h; return false; } return true;
    }, IntPtr.Zero);
    return found;
  }
  public static IntPtr FindNth(IntPtr root, string className, int index) {
    int current=0; IntPtr found=IntPtr.Zero;
    EnumChildWindows(root,(h,d)=>{
      var b=new StringBuilder(256); GetClassName(h,b,b.Capacity);
      if(b.ToString()==className && current++==index) {found=h;return false;} return true;
    },IntPtr.Zero); return found;
  }
  public static string Text(IntPtr hwnd) {
    var b = new StringBuilder(2048); GetWindowText(hwnd,b,b.Capacity); return b.ToString();
  }
  public static string Status(IntPtr hwnd) {
    // SB_GETTEXT is above WM_USER; Windows does not marshal its buffer across processes.
    uint pid; GetWindowThreadProcessId(hwnd,out pid);
    var process = OpenProcess(0x0438,false,pid);
    var remote = VirtualAllocEx(process,IntPtr.Zero,new UIntPtr(8192),0x3000,4);
    try {
      SendMessage(hwnd,0x040D,new IntPtr(255),remote);
      var bytes = new byte[8192]; UIntPtr read;
      if (!ReadProcessMemory(process,remote,bytes,new UIntPtr(8192),out read)) throw new Exception("Status read failed");
      if (bytes[0] == 0 && bytes[1] == 0) {
        SendMessage(hwnd,0x040D,IntPtr.Zero,remote);
        ReadProcessMemory(process,remote,bytes,new UIntPtr(8192),out read);
      }
      return Encoding.Unicode.GetString(bytes).Split('\0')[0];
    } finally {
      VirtualFreeEx(process,remote,UIntPtr.Zero,0x8000); CloseHandle(process);
    }
  }
  public static string ComboItem(IntPtr hwnd, int index) {
    var b = new StringBuilder(1024); TextMessage(hwnd,0x0148,new IntPtr(index),b); return b.ToString();
  }
  public static void SetText(IntPtr hwnd, string text) {
    TextMessage(hwnd,0x000C,IntPtr.Zero,new StringBuilder(text));
  }
}
'@
[void][DesktopProbe]::SetThreadDpiAwarenessContext([IntPtr](-4))

$projectRoot = Split-Path -Parent $PSScriptRoot
$evidence = Join-Path $projectRoot 'build/evidence'
[void][IO.Directory]::CreateDirectory($evidence)
$fixtureRoot = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) ('FoodSystem.Desktop.Smoke.' + [guid]::NewGuid())))
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
$listener.Start(); $port = $listener.LocalEndpoint.Port; $listener.Stop()

function Start-FixtureProcess($name, $isServer, $arguments = "") {
    $info = [Diagnostics.ProcessStartInfo]::new((Join-Path $projectRoot "build/delphi/$name.exe"))
    $info.UseShellExecute = $false
    $info.Arguments = $arguments
    if ($name -eq "FoodSystem.AdminTool") { $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true }
    $info.CreateNoWindow = $true
    $info.EnvironmentVariables['FOOD_SYSTEM_API_PORT'] = [string]$port
    $info.EnvironmentVariables['FOOD_SYSTEM_DATA_DIR'] = Join-Path $fixtureRoot 'server'
    $info.EnvironmentVariables['FOOD_SYSTEM_DESKTOP_DATA_DIR'] = Join-Path $fixtureRoot 'desktop'
    if ($isServer) { $info.RedirectStandardInput = $true }
    return [Diagnostics.Process]::Start($info)
}
function Find-Control($text, $byClass = $false) {
    $handle = [DesktopProbe]::Find($script:window, $text, $byClass)
    if ($handle -eq [IntPtr]::Zero) { throw "Controle não encontrado: $text" }
    return $handle
}
function Click-Control($text) {
    [void][DesktopProbe]::SendMessage((Find-Control $text), 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 200
}
function Capture($name) {
    $rect = [DesktopProbe+RECT]::new()
    [void][DesktopProbe]::GetWindowRect($script:window, [ref]$rect)
    $image = [Drawing.Bitmap]::new(($rect.Right - $rect.Left), ($rect.Bottom - $rect.Top))
    $graphics = [Drawing.Graphics]::FromImage($image)
    $dc = $graphics.GetHdc()
    try {
        if (![DesktopProbe]::PrintWindow($script:window, $dc, 2)) { throw 'PrintWindow falhou.' }
    } finally { $graphics.ReleaseHdc($dc); $graphics.Dispose() }
    try { $image.Save((Join-Path $evidence $name), [Drawing.Imaging.ImageFormat]::Png) }
    finally { $image.Dispose() }
}
function Set-Style($index) {
    $combo = Find-Control 'TComboBox' $true
    [void][DesktopProbe]::SendMessage($combo, 0x014E, [IntPtr]$index, [IntPtr]::Zero)
    $parent = [DesktopProbe]::GetParent($combo)
    [void][DesktopProbe]::SendMessage($parent, 0x0111, [IntPtr]0x10000, $combo)
    Start-Sleep -Milliseconds 350
    $desktop.Refresh(); $script:window = $desktop.MainWindowHandle
}
function Wait-Health($expected) {
    for ($attempt = 0; $attempt -lt 80; $attempt++) {
        $status = [DesktopProbe]::Status((Find-Control 'TStatusBar' $true))
        if ($status.Contains($expected)) { return $status }
        Start-Sleep -Milliseconds 100
    }
    throw "Status esperado '$expected' não recebido. Atual: $status"
}

function Wait-Enabled($caption, $expected) {
    for ($attempt = 0; $attempt -lt 100; $attempt++) {
        if ([DesktopProbe]::IsWindowEnabled((Find-Control $caption)) -eq $expected) { return }
        Start-Sleep -Milliseconds 100
    }
    Capture "vcl-access-failure.png"
    throw "Estado inesperado do controle: $caption"
}
function Set-AccessCredentials {
    $group = Find-Control 'Identificação'
    $login = [DesktopProbe]::FindNth($group, 'TEdit', 0)
    $password = [DesktopProbe]::FindNth($group, 'TEdit', 1)
    if ($login -eq [IntPtr]::Zero -or $password -eq [IntPtr]::Zero) { throw 'Campos de acesso ausentes.' }
    if ([DesktopProbe]::SendMessage($login, 0x00D2, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32() -ne 0) {
        $swap = $login; $login = $password; $password = $swap
    }
    [DesktopProbe]::SetText($login, 'fixture.admin')
    [DesktopProbe]::SetText($password, 'FoodSystem public UI fixture password')
}

$server = $null; $desktop = $null
try {
    if ($Security) {
        $bootstrap = Start-FixtureProcess 'FoodSystem.AdminTool' $true 'bootstrap'
        try {
            foreach ($line in @('CRIAR ADMINISTRADOR', 'fixture.admin', 'Public Fixture Administrator', 'FoodSystem public UI fixture password', 'FoodSystem public UI fixture password')) {
                $bootstrap.StandardInput.WriteLine($line)
            }
            $bootstrap.StandardInput.Close()
            if (!$bootstrap.WaitForExit(15000)) { $bootstrap.Kill(); throw 'Timeout do bootstrap de teste.' }
            if ($bootstrap.ExitCode -ne 0) { throw $bootstrap.StandardError.ReadToEnd() }
        } finally { $bootstrap.Dispose() }
    }
    $server = Start-FixtureProcess 'FoodSystem.Server' $true
    $desktop = Start-FixtureProcess 'FoodSystem.Desktop' $false
    for ($attempt = 0; $attempt -lt 70; $attempt++) {
        $desktop.Refresh(); $script:window = $desktop.MainWindowHandle
        if ($script:window -ne [IntPtr]::Zero -and
            [DesktopProbe]::Find($script:window, 'TStatusBar', $true) -ne [IntPtr]::Zero -and
            [DesktopProbe]::Find($script:window, 'TComboBox', $true) -ne [IntPtr]::Zero) { break }
        if ($desktop.HasExited) { throw 'Desktop encerrou na inicializacao.' }
        Start-Sleep -Milliseconds 100
    }
    if ($script:window -eq [IntPtr]::Zero) { throw 'Janela VCL não encontrada.' }
    [void][DesktopProbe]::ShowWindow($script:window, 9)
    [void][DesktopProbe]::SetWindowPos($script:window, [IntPtr]::Zero, 20, 20, 1280, 1000, 0x0004)
    Start-Sleep -Milliseconds 400
    $initial = [DesktopProbe]::Status((Find-Control 'TStatusBar' $true))
    if (!$initial.Contains('API não verificada')) { throw "Status inicial incorreto: $initial" }
    Capture 'vcl-dashboard-light.png'
    if ($Security) {
        Click-Control '4   Acesso'
        Capture 'vcl-access-light.png'
        Set-AccessCredentials
        Click-Control 'Entrar'
        Wait-Enabled 'Sair' $true
        Click-Control 'Verificar sessão'
        Wait-Enabled 'Sair' $true
        Capture 'vcl-session-light.png'
        Click-Control '1   Dashboard'
    }
    Click-Control 'Verificar API'
    Write-Output (Wait-Health 'API respondeu /health')
    Capture 'vcl-dashboard-api.png'
    $combo = Find-Control 'TComboBox' $true
    $count = [DesktopProbe]::SendMessage($combo, 0x0146, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32()
    $darkIndex = -1; $darkName = ''
    for ($index = 0; $index -lt $count; $index++) {
        $styleName = [DesktopProbe]::ComboItem($combo, $index)
        if ($styleName -like '*Dark*') { $darkIndex = $index; $darkName = $styleName }
    }
    if ($darkIndex -lt 0) { throw 'Estilo escuro não instalado neste ambiente de validacao.' }
    Set-Style $darkIndex
    $saved = [IO.File]::ReadAllText((Join-Path $fixtureRoot 'desktop/theme.txt')).Trim()
    if ($saved -ne $darkName) { throw 'Tema selecionado não foi persistido.' }
    Capture 'vcl-dashboard-dark.png'
    if ($Security) {
        Click-Control '4   Acesso'
        Capture 'vcl-session-dark.png'
        Click-Control '1   Dashboard'
    }
    $scroll = Find-Control 'TScrollBox' $true
    [void][DesktopProbe]::SendMessage($scroll, 0x0115, [IntPtr]7, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 200
    Capture 'vcl-tables-dark.png'
    [void][DesktopProbe]::SendMessage($scroll, 0x0115, [IntPtr]6, [IntPtr]::Zero)
    Click-Control 'Menu'
    [void](Find-Control '1')
    Capture 'vcl-menu-collapsed.png'
    Click-Control 'Menu'
    Click-Control '2   Listagem exemplo'
    $list = Find-Control 'TListView' $true
    $edit = Find-Control 'TEdit' $true
    [DesktopProbe]::SetText($edit, 'EX-002')
    Start-Sleep -Milliseconds 200
    if ([DesktopProbe]::SendMessage($list, 0x1004, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32() -ne 1) { throw 'Filtro VCL falhou.' }
    [DesktopProbe]::SetText($edit, '')
    Capture 'vcl-listing-dark.png'
    Click-Control '3   Formulário-base'
    Capture 'vcl-form-dark.png'
    if ($Security) {
        Click-Control '4   Acesso'
        Click-Control 'Sair'
        Wait-Enabled 'Entrar' $true
        Capture 'vcl-logout-dark.png'
    }
    $server.StandardInput.WriteLine()
    if (!$server.WaitForExit(5000)) { throw 'Servidor não encerrou.' }
    Click-Control 'Verificar API'
    Write-Output (Wait-Health 'Falha na API:')
    if ($Security) {
        Set-AccessCredentials
        Click-Control 'Entrar'
        Wait-Enabled 'Entrar' $true
        if ([DesktopProbe]::IsWindowEnabled((Find-Control 'Sair'))) { throw 'API offline criou sessao local.' }
        Capture 'vcl-access-offline-dark.png'
    }
    $desktop.CloseMainWindow() | Out-Null
    if (!$desktop.WaitForExit(7000)) { throw 'Desktop não encerrou.' }
    $desktop.Dispose(); $desktop = Start-FixtureProcess 'FoodSystem.Desktop' $false
    for ($attempt = 0; $attempt -lt 70; $attempt++) {
        $desktop.Refresh(); $script:window = $desktop.MainWindowHandle
        if ($script:window -ne [IntPtr]::Zero -and
            [DesktopProbe]::Find($script:window, 'TComboBox', $true) -ne [IntPtr]::Zero) { break }
        Start-Sleep -Milliseconds 100
    }
    $combo = Find-Control 'TComboBox' $true
    $selected = [DesktopProbe]::SendMessage($combo, 0x0147, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32()
    if ([DesktopProbe]::ComboItem($combo, $selected) -ne $darkName) { throw 'Tema não restaurado ao reabrir.' }
    Capture 'vcl-theme-restored.png'
    if ($Security) {
        Click-Control '4   Acesso'
        if ([DesktopProbe]::IsWindowEnabled((Find-Control 'Sair'))) { throw 'Token persistido apos reabrir.' }
        $files = @(Get-ChildItem -LiteralPath (Join-Path $fixtureRoot 'desktop') -File)
        if ($files.Count -ne 1 -or $files[0].Name -ne 'theme.txt') { throw 'Arquivo inesperado na preferencia desktop.' }
        Write-Output 'VCL seguranca: login real, identidade, logout, offline e ausencia de token persistido passaram.'
    }
    Write-Output "VCL: navegação, menu, filtro, API online/offline e tema persistido passaram. Estilos: $count."
} finally {
    if ($null -ne $desktop) {
        if (!$desktop.HasExited) {
            [void]$desktop.CloseMainWindow()
            if (!$desktop.WaitForExit(7000)) { $desktop.Kill(); $desktop.WaitForExit() }
        }
        $desktop.Dispose()
    }
    if ($null -ne $server) {
        if (!$server.HasExited) {
            $server.StandardInput.WriteLine()
            if (!$server.WaitForExit(5000)) { $server.Kill(); $server.WaitForExit() }
        }
        $server.Dispose()
    }
    $tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if (!$fixtureRoot.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($fixtureRoot) -notlike 'FoodSystem.Desktop.Smoke.*') { throw 'Diretorio de fixture inseguro.' }
    if (Test-Path -LiteralPath $fixtureRoot) { Remove-Item -LiteralPath $fixtureRoot -Recurse -Force }
}
