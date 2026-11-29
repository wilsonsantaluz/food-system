param([switch]$Security)
$ErrorActionPreference = 'Stop'
# Windows PowerShell 5.1: a UTF-8 console encoding with preamble injects a BOM into
# the first line written to child processes' stdin (breaking the bootstrap confirmation).
[Console]::InputEncoding = [Text.UTF8Encoding]::new($false)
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
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp);
  public static void ClickTab(IntPtr tab, int index) {
    // TCM_GETITEMRECT (0x130A) writes a RECT into the target process memory.
    uint pid; GetWindowThreadProcessId(tab,out pid);
    var process = OpenProcess(0x0438,false,pid);
    var remote = VirtualAllocEx(process,IntPtr.Zero,new UIntPtr(64),0x3000,4);
    try {
      if (SendMessage(tab,0x130A,new IntPtr(index),remote) == IntPtr.Zero) throw new Exception("Tab rect failed");
      var bytes = new byte[16]; UIntPtr read;
      ReadProcessMemory(process,remote,bytes,new UIntPtr(16),out read);
      int x = (BitConverter.ToInt32(bytes,0) + BitConverter.ToInt32(bytes,8)) / 2;
      int y = (BitConverter.ToInt32(bytes,4) + BitConverter.ToInt32(bytes,12)) / 2;
      var lp = new IntPtr((y << 16) | (x & 0xFFFF));
      SendMessage(tab,0x0201,new IntPtr(1),lp); SendMessage(tab,0x0202,IntPtr.Zero,lp);
    } finally { VirtualFreeEx(process,remote,UIntPtr.Zero,0x8000); CloseHandle(process); }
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
function Find-In($root, $text, $byClass = $false) {
    $handle = [DesktopProbe]::Find($root, $text, $byClass)
    if ($handle -eq [IntPtr]::Zero) { throw "Controle não encontrado: $text" }
    return $handle
}
function Click-In($root, $text) {
    [void][DesktopProbe]::SendMessage((Find-In $root $text), 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 250
}
function Open-Page($caption, $frameClass, $capture) {
    Click-Control $caption
    Start-Sleep -Milliseconds 900
    $frame = Find-Control $frameClass $true
    if ($capture) { Capture $capture }
    return $frame
}
function Open-Tab($frame, $index, $capture) {
    $pages = [DesktopProbe]::FindNth($frame, 'TPageControl', 0)
    [DesktopProbe]::ClickTab($pages, $index)
    Start-Sleep -Milliseconds 900
    if ($capture) { Capture $capture }
}
function List-Count($root) {
    return [DesktopProbe]::SendMessage([DesktopProbe]::FindNth($root, 'TListView', 0), 0x1004, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32()
}
function Api($method, $path, $body, $token) {
    $headers = @{ Accept = 'application/json' }
    if ($token) { $headers.Authorization = 'Bearer ' + $token }
    $arguments = @{ Uri = "http://127.0.0.1:$port$path"; Method = $method; Headers = $headers; UseBasicParsing = $true }
    if ($null -ne $body) {
        $arguments.Body = [Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Compress))
        $arguments.ContentType = 'application/json; charset=utf-8'
    }
    return Invoke-RestMethod @arguments
}
function Seed-Data {
    # Dados sintéticos e públicos criados pela API real (nunca direto no SQLite).
    $session = Api 'POST' '/v1/sessions' @{ login = 'fixture.admin'; password = 'FoodSystem public UI fixture password' }
    $token = $session.token
    $group = Api 'POST' '/v1/economic-groups' @{ name = 'Grupo Demonstração' } $token
    $company = Api 'POST' '/v1/companies' @{ name = 'Restaurante Exemplo'; economic_group_id = $group.id } $token
    $unit = Api 'POST' '/v1/establishments' @{ name = 'Unidade Centro'; company_id = $company.id; cnpj = $null } $token
    $base = '/v1/companies/' + $company.id
    $drinks = Api 'POST' "$base/categories" @{ name = 'Bebidas'; position = 1 } $token
    $dishes = Api 'POST' "$base/categories" @{ name = 'Pratos'; position = 2 } $token
    $un = Api 'POST' "$base/units" @{ code = 'UN'; description = 'Unidade' } $token
    $products = @()
    foreach ($p in @(@('SUCO', 'Suco de laranja', $drinks.id, 900), @('REFRI', 'Refrigerante lata', $drinks.id, 700),
                     @('PF01', 'Prato feito do dia', $dishes.id, 3200))) {
        $products += Api 'POST' "$base/products" @{ code = $p[0]; description = $p[1]; category_id = $p[2]; unit_id = $un.id } $token
    }
    $est = '/v1/establishments/' + $unit.id
    $menu = Api 'POST' "$est/menus" @{ name = 'Cardápio do salão'; channel = 'salon' } $token
    $prices = @(900, 700, 3200)
    for ($i = 0; $i -lt 3; $i++) {
        [void](Api 'POST' "$est/menu-items" @{ menu_id = $menu.id; product_id = $products[$i].id; position = $i } $token)
        [void](Api 'POST' "$est/prices" @{ product_id = $products[$i].id; channel = 'salon'; valid_from = '2026-01-01T03:00:00Z'; amount_cents = $prices[$i] } $token)
    }
    $hall = Api 'POST' "$est/rooms" @{ name = 'Salão principal'; position = 1 } $token
    $terrace = Api 'POST' "$est/rooms" @{ name = 'Varanda'; position = 2 } $token
    foreach ($m in 1..6) { [void](Api 'POST' "$est/tables" @{ room_id = $hall.id; identification = ('M{0:D2}' -f $m); capacity = 4; position = $m } $token) }
    foreach ($m in 1..3) { [void](Api 'POST' "$est/tables" @{ room_id = $terrace.id; identification = ('V{0:D2}' -f $m); capacity = 2; position = $m } $token) }
    [void](Api 'DELETE' '/v1/sessions/current' $null $token)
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
function Find-StyleCombo {
    # Há vários combos no cabeçalho (empresa, filial, tema): o de tema lista os estilos VCL.
    for ($i = 0; $i -lt 300; $i++) {
        $combo = [DesktopProbe]::FindNth($script:window, 'TComboBox', $i)
        if ($combo -eq [IntPtr]::Zero) { break }
        $count = [DesktopProbe]::SendMessage($combo, 0x0146, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32()
        for ($j = 0; $j -lt $count; $j++) {
            if ([DesktopProbe]::ComboItem($combo, $j) -like 'Windows*') { return $combo }
        }
    }
    throw 'Seletor de tema não encontrado.'
}
function Set-Style($index) {
    $combo = Find-StyleCombo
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
    for ($attempt = 0; $attempt -lt 50; $attempt++) {
        try { [void](Invoke-RestMethod "http://127.0.0.1:$port/health" -UseBasicParsing); break } catch { Start-Sleep -Milliseconds 100 }
    }
    if ($Security) { Seed-Data }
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
        Click-Control '2   Acesso'
        Capture 'vcl-access-light.png'
        Set-AccessCredentials
        Click-Control 'Entrar'
        Wait-Enabled 'Sair' $true
        Write-Output (Wait-Health 'Conectado como')
        Click-Control 'Verificar sessão'
        Wait-Enabled 'Sair' $true
        Capture 'vcl-session-light.png'
        Click-Control '1   Dashboard'
        Start-Sleep -Milliseconds 1200
        Capture 'vcl-dashboard-real-light.png'
        # Cadastros reais pela interface: categoria criada pela tela, lida de volta da API.
        $catalog = Open-Page '5   Catálogo' 'TCatalogFrame' 'vcl-catalog-categories-light.png'
        $tab = Find-In $catalog 'Categorias'
        $before = List-Count $tab
        if ($before -ne 2) { throw "Categorias semeadas não listadas: $before" }
        Click-In $tab 'Novo'
        $editor = Find-In $tab 'Dados da categoria'
        $nameEdit = [DesktopProbe]::FindNth($editor, 'TEdit', 0)
        if ([DesktopProbe]::Text($nameEdit) -eq '0') { $nameEdit = [DesktopProbe]::FindNth($editor, 'TEdit', 1) }
        [DesktopProbe]::SetText($nameEdit, 'Sobremesas')
        Click-In $tab 'Salvar'
        for ($attempt = 0; $attempt -lt 40 -and (List-Count $tab) -ne 3; $attempt++) { Start-Sleep -Milliseconds 100 }
        if ((List-Count $tab) -ne 3) { throw 'Categoria criada pela interface não apareceu na lista.' }
        Capture 'vcl-catalog-saved-light.png'
        Open-Tab $catalog 2 'vcl-catalog-products-light.png'
        $menus = Open-Page '6   Cardápios e preços' 'TMenusFrame' 'vcl-menus-light.png'
        Open-Tab $menus 2 'vcl-prices-light.png'
        Open-Tab $menus 3 'vcl-menu-preview-light.png'
        $floor = Open-Page '7   Salão e mesas' 'TFloorFrame' $null
        Open-Tab $floor 1 'vcl-tables-light.png'
        Open-Tab $floor 2 'vcl-floor-map-light.png'
        $users = Open-Page '4   Usuários e perfis' 'TUsersFrame' 'vcl-users-light.png'
        Open-Tab $users 1 'vcl-roles-light.png'
        [void](Open-Page '3   Organização' 'TOrganizationFrame' 'vcl-organization-light.png')
        Click-Control '1   Dashboard'
    }
    Click-Control 'Verificar API'
    Write-Output (Wait-Health 'API respondeu /health')
    Capture 'vcl-dashboard-api.png'
    $combo = Find-StyleCombo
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
        Start-Sleep -Milliseconds 800
        Capture 'vcl-dashboard-real-dark.png'
        $catalog = Open-Page '5   Catálogo' 'TCatalogFrame' $null
        Open-Tab $catalog 2 'vcl-catalog-products-dark.png'
        $floor = Open-Page '7   Salão e mesas' 'TFloorFrame' $null
        Open-Tab $floor 2 'vcl-floor-map-dark.png'
        $menus = Open-Page '6   Cardápios e preços' 'TMenusFrame' $null
        Open-Tab $menus 3 'vcl-menu-preview-dark.png'
        Click-Control '2   Acesso'
        Capture 'vcl-session-dark.png'
        Click-Control '1   Dashboard'
    }
    Click-Control 'Menu'
    [void](Find-Control '1')
    Capture 'vcl-menu-collapsed.png'
    Click-Control 'Menu'
    if ($Security) {
        Click-Control '2   Acesso'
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
    $combo = Find-StyleCombo
    $selected = [DesktopProbe]::SendMessage($combo, 0x0147, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32()
    if ([DesktopProbe]::ComboItem($combo, $selected) -ne $darkName) { throw 'Tema não restaurado ao reabrir.' }
    Capture 'vcl-theme-restored.png'
    if ($Security) {
        Click-Control '2   Acesso'
        if ([DesktopProbe]::IsWindowEnabled((Find-Control 'Sair'))) { throw 'Token persistido apos reabrir.' }
        $files = @(Get-ChildItem -LiteralPath (Join-Path $fixtureRoot 'desktop') -File)
        if ($files.Count -ne 1 -or $files[0].Name -ne 'theme.txt') { throw 'Arquivo inesperado na preferencia desktop.' }
        Write-Output 'VCL seguranca: login real, identidade, logout, offline e ausencia de token persistido passaram.'
    }
    Write-Output "VCL: navegação, menu, cadastros, API online/offline e tema persistido passaram. Estilos: $count."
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
