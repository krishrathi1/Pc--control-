# Revrag Windows input bridge.
# Supports one-shot (-Encoded <base64 JSON>) and persistent stdin mode (-Stream).
param([string]$Encoded = "", [switch]$Stream)

$ErrorActionPreference = "Stop"

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Drawing

Add-Type -ReferencedAssemblies @("UIAutomationClient", "UIAutomationTypes", "WindowsBase", "System.Drawing") @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Automation;
public class RevragNativeInput {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int nIndex);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, UIntPtr dwExtraInfo);
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr value);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll", SetLastError = true)] public static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);
  [DllImport("user32.dll")] public static extern short VkKeyScanW(char ch);
  [DllImport("user32.dll")] public static extern uint MapVirtualKeyW(uint uCode, uint uMapType);

  [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint type; public InputUnion U; }
  [StructLayout(LayoutKind.Explicit)] public struct InputUnion { [FieldOffset(0)] public KEYBDINPUT ki; [FieldOffset(0)] public MOUSEINPUT mi; }
  [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

  static INPUT KeyInput(ushort scan, uint flags) {
    INPUT input = new INPUT();
    input.type = 1;
    input.U.ki.wScan = scan;
    input.U.ki.dwFlags = flags;
    return input;
  }

  static INPUT VkInput(ushort vk, uint flags) {
    INPUT input = new INPUT();
    input.type = 1;
    input.U.ki.wVk = vk;
    input.U.ki.dwFlags = flags;
    return input;
  }

  // Apps ignore a Unicode LF/TAB packet, so newlines and tabs are sent as real key presses.
  public static INPUT[] TextInputs(string text) {
    var inputs = new System.Collections.Generic.List<INPUT>();
    foreach (char ch in text.Replace("\r\n", "\n")) {
      ushort vk = (ushort)(ch == '\n' || ch == '\r' ? 0x0D : ch == '\t' ? 0x09 : 0);
      if (vk != 0) {
        inputs.Add(VkInput(vk, 0));
        inputs.Add(VkInput(vk, 0x0002));
      } else {
        inputs.Add(KeyInput((ushort)ch, 0x0004));
        inputs.Add(KeyInput((ushort)ch, 0x0004 | 0x0002));
      }
    }
    return inputs.ToArray();
  }

  public static void TypeUnicode(string text) {
    int cb = Marshal.SizeOf(typeof(INPUT));
    foreach (char raw in text.Replace("\r\n", "\n")) {
      if (raw == '\n' || raw == '\r') {
        INPUT[] ent = new INPUT[] { VkInput(0x0D, 0), VkInput(0x0D, 0x0002) };
        if (SendInput(2, ent, cb) == 0) throw new Exception("Windows blocked Enter input.");
        System.Threading.Thread.Sleep(4);
        continue;
      }
      if (raw == '\t') {
        INPUT[] tab = new INPUT[] { VkInput(0x09, 0), VkInput(0x09, 0x0002) };
        if (SendInput(2, tab, cb) == 0) throw new Exception("Windows blocked Tab input.");
        System.Threading.Thread.Sleep(4);
        continue;
      }
      short mapped = (raw >= ' ' && raw <= '~') ? VkKeyScanW(raw) : (short)-1;
      if (mapped != -1 && (mapped & 0xFF) != 0xFF && (mapped & 0x0600) == 0) {
        ushort vk = (ushort)(mapped & 0xFF);
        ushort scan = (ushort)MapVirtualKeyW(vk, 0);
        bool shift = (mapped & 0x0100) != 0;
        var list = new List<INPUT>();
        if (shift) {
          INPUT sd = VkInput(0x10, 0);
          sd.U.ki.wScan = (ushort)MapVirtualKeyW(0x10, 0);
          list.Add(sd);
        }
        INPUT kd = VkInput(vk, 0);
        kd.U.ki.wScan = scan;
        list.Add(kd);
        INPUT ku = VkInput(vk, 0x0002);
        ku.U.ki.wScan = scan;
        list.Add(ku);
        if (shift) {
          INPUT su = VkInput(0x10, 0x0002);
          su.U.ki.wScan = (ushort)MapVirtualKeyW(0x10, 0);
          list.Add(su);
        }
        INPUT[] arr = list.ToArray();
        if (SendInput((uint)arr.Length, arr, cb) == 0)
          throw new Exception("Windows blocked keyboard input.");
      } else {
        INPUT[] pair = new INPUT[] { KeyInput((ushort)raw, 0x0004), KeyInput((ushort)raw, 0x0004 | 0x0002) };
        if (SendInput(2, pair, cb) == 0)
          throw new Exception("Windows blocked Unicode input.");
      }
      System.Threading.Thread.Sleep(4);
    }
  }

  public static void KeyChord(ushort[] mods, ushort vk) {
    INPUT[] inputs = new INPUT[mods.Length * 2 + 2];
    int i = 0;
    foreach (ushort m in mods) inputs[i++] = VkInput(m, 0);
    inputs[i++] = VkInput(vk, 0);
    inputs[i++] = VkInput(vk, 0x0002);
    for (int j = mods.Length - 1; j >= 0; j--) inputs[i++] = VkInput(mods[j], 0x0002);
    if (SendInput((uint)inputs.Length, inputs, Marshal.SizeOf(typeof(INPUT))) == 0)
      throw new Exception("Windows blocked keyboard input.");
  }
}

public class RevragUiaHit {
  public string name;
  public string role;
  public double x;
  public double y;
  public double width;
  public double height;
  public string window;
  public string control;
}

public class RevragUia {
  static bool IsInteractive(ControlType ct) {
    return ct == ControlType.Button || ct == ControlType.Edit || ct == ControlType.MenuItem ||
           ct == ControlType.TabItem || ct == ControlType.Hyperlink || ct == ControlType.ListItem ||
           ct == ControlType.TreeItem || ct == ControlType.CheckBox || ct == ControlType.RadioButton ||
           ct == ControlType.ComboBox || ct == ControlType.SplitButton || ct == ControlType.Text;
  }

  public static List<RevragUiaHit> Query(string query, int limit) {
    var hits = new List<RevragUiaHit>();
    IntPtr hwnd = RevragNativeInput.GetForegroundWindow();
    if (hwnd == IntPtr.Zero) return hits;
    AutomationElement root = null;
    try { root = AutomationElement.FromHandle(hwnd); } catch { return hits; }
    if (root == null) return hits;

    double sw = Math.Max(1, RevragNativeInput.GetSystemMetrics(0));
    double sh = Math.Max(1, RevragNativeInput.GetSystemMetrics(1));
    string winToken = hwnd.ToInt64().ToString();
    string q = (query ?? "").Trim().ToLowerInvariant();
    var walker = TreeWalker.ControlViewWalker;
    var queue = new Queue<AutomationElement>();
    queue.Enqueue(root);
    int visited = 0;

    while (queue.Count > 0 && visited < 450 && hits.Count < limit) {
      var el = queue.Dequeue();
      visited++;
      try {
        var cur = el.Current;
        if (!cur.IsOffscreen) {
          Rect r = cur.BoundingRectangle;
          if (!r.IsEmpty && r.Width >= 4 && r.Height >= 4 && r.Right > 0 && r.Bottom > 0 && r.Left < sw && r.Top < sh) {
            string name = (cur.Name ?? "").Trim();
            string role = (cur.ControlType != null ? cur.ControlType.ProgrammaticName.Replace("ControlType.", "") : "Control").ToLowerInvariant();
            bool match = string.IsNullOrEmpty(q) ? (IsInteractive(cur.ControlType) && !string.IsNullOrEmpty(name)) : (!string.IsNullOrEmpty(name) && name.ToLowerInvariant().Contains(q));
            if (match && !string.IsNullOrEmpty(name)) {
              double x1 = Math.Max(0, r.Left);
              double y1 = Math.Max(0, r.Top);
              double x2 = Math.Min(sw, r.Right);
              double y2 = Math.Min(sh, r.Bottom);
              if (x2 - x1 >= 4 && y2 - y1 >= 4) {
                hits.Add(new RevragUiaHit {
                  name = name.Length > 120 ? name.Substring(0, 120) : name,
                  role = role,
                  x = Math.Round((x1 / sw) * 1000.0),
                  y = Math.Round((y1 / sh) * 1000.0),
                  width = Math.Round(((x2 - x1) / sw) * 1000.0),
                  height = Math.Round(((y2 - y1) / sh) * 1000.0),
                  window = winToken,
                  control = "uia_" + visited
                });
              }
            }
          }
        }
        var child = walker.GetFirstChild(el);
        int children = 0;
        while (child != null && children < 80) {
          queue.Enqueue(child);
          child = walker.GetNextSibling(child);
          children++;
        }
      } catch { }
    }
    return hits;
  }
}

public class RevragCapture {
  static Bitmap _full = null;
  static Bitmap _scaled = null;
  static ImageCodecInfo _jpegCodec = null;

  static ImageCodecInfo JpegCodec() {
    if (_jpegCodec != null) return _jpegCodec;
    foreach (var c in ImageCodecInfo.GetImageEncoders()) {
      if (c.MimeType == "image/jpeg") { _jpegCodec = c; break; }
    }
    return _jpegCodec;
  }

  public static string GrabJpegBase64(int outW, int outH, long quality) {
    int sw = Math.Max(1, RevragNativeInput.GetSystemMetrics(0));
    int sh = Math.Max(1, RevragNativeInput.GetSystemMetrics(1));
    if (_full == null || _full.Width != sw || _full.Height != sh) {
      if (_full != null) _full.Dispose();
      _full = new Bitmap(sw, sh, PixelFormat.Format32bppRgb);
    }
    using (var g = Graphics.FromImage(_full)) {
      g.CopyFromScreen(0, 0, 0, 0, new System.Drawing.Size(sw, sh), CopyPixelOperation.SourceCopy);
    }
    int tw = Math.Max(1, outW);
    int th = Math.Max(1, outH);
    if (_scaled == null || _scaled.Width != tw || _scaled.Height != th) {
      if (_scaled != null) _scaled.Dispose();
      _scaled = new Bitmap(tw, th, PixelFormat.Format24bppRgb);
    }
    using (var g2 = Graphics.FromImage(_scaled)) {
      g2.InterpolationMode = InterpolationMode.Bilinear;
      g2.CompositingQuality = CompositingQuality.HighSpeed;
      g2.DrawImage(_full, 0, 0, tw, th);
    }
    using (var ms = new MemoryStream()) {
      var ep = new EncoderParameters(1);
      ep.Param[0] = new EncoderParameter(Encoder.Quality, quality);
      _scaled.Save(ms, JpegCodec(), ep);
      return Convert.ToBase64String(ms.GetBuffer(), 0, (int)ms.Length);
    }
  }
}
"@

try { [RevragNativeInput]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null } catch { try { [RevragNativeInput]::SetProcessDPIAware() | Out-Null } catch {} }

function Decode-Command([string]$text) {
  return [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($text))
}

function Move-Pointer([int]$x, [int]$y) {
  if (-not [RevragNativeInput]::SetCursorPos($x, $y)) { throw "Windows could not move the pointer." }
}

function Send-Mouse([uint32]$flags, [int]$dx = 0, [int]$dy = 0, [int]$data = 0) {
  $u = [BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$data), 0)
  [RevragNativeInput]::mouse_event($flags, [uint32]$dx, [uint32]$dy, $u, [UIntPtr]::Zero)
}

function Key-Vk([string]$key) {
  $k = $key.ToLower()
  switch ($k) {
    "enter" { return 0x0D }
    "return" { return 0x0D }
    "tab" { return 0x09 }
    "space" { return 0x20 }
    "spacebar" { return 0x20 }
    "backspace" { return 0x08 }
    "bksp" { return 0x08 }
    "delete" { return 0x2E }
    "del" { return 0x2E }
    "esc" { return 0x1B }
    "escape" { return 0x1B }
    "left" { return 0x25 }
    "arrowleft" { return 0x25 }
    "up" { return 0x26 }
    "arrowup" { return 0x26 }
    "right" { return 0x27 }
    "arrowright" { return 0x27 }
    "down" { return 0x28 }
    "arrowdown" { return 0x28 }
    "home" { return 0x24 }
    "end" { return 0x23 }
    "pageup" { return 0x21 }
    "pgup" { return 0x21 }
    "prior" { return 0x21 }
    "pagedown" { return 0x22 }
    "pgdn" { return 0x22 }
    "next" { return 0x22 }
    "insert" { return 0x2D }
    "ins" { return 0x2D }
    "ctrl" { return 0x11 }
    "control" { return 0x11 }
    "control_l" { return 0x11 }
    "primary" { return 0x11 }
    "shift" { return 0x10 }
    "alt" { return 0x12 }
    "alt_l" { return 0x12 }
    "option" { return 0x12 }
    "super" { return 0x5B }
    "super_l" { return 0x5B }
    "meta" { return 0x5B }
    "win" { return 0x5B }
    "cmd" { return 0x5B }
    "command" { return 0x5B }
    "capslock" { return 0x14 }
    "menu" { return 0x5D }
    "print" { return 0x2C }
    "pause" { return 0x13 }
    "-" { return 0xBD }
    "minus" { return 0xBD }
    "=" { return 0xBB }
    "equal" { return 0xBB }
    "plus" { return 0xBB }
    "," { return 0xBC }
    "comma" { return 0xBC }
    "." { return 0xBE }
    "period" { return 0xBE }
    "/" { return 0xBF }
    "slash" { return 0xBF }
    ";" { return 0xBA }
    "semicolon" { return 0xBA }
    "'" { return 0xDE }
    "apostrophe" { return 0xDE }
    "[" { return 0xDB }
    "bracketleft" { return 0xDB }
    "]" { return 0xDD }
    "bracketright" { return 0xDD }
    "\" { return 0xDC }
    "backslash" { return 0xDC }
    '`' { return 0xC0 }
    "grave" { return 0xC0 }
  }
  if ($k.Length -eq 1) {
    $c = [int][char]$k
    if ($c -ge 97 -and $c -le 122) { return $c - 32 }
    if ($c -ge 48 -and $c -le 57) { return $c }
  }
  if ($k -match '^f([1-9]|1[0-2])$') { return 0x70 + ([int]$Matches[1] - 1) }
  throw "Unsupported key '$key' in Windows bridge"
}

function Invoke-CommandObject($cmd) {
  switch ($cmd.cmd) {
    "move" { Move-Pointer ([int]$cmd.x) ([int]$cmd.y) }
    "click" {
      $left = 0x0002; $leftUp = 0x0004
      $right = 0x0008; $rightUp = 0x0010
      $middle = 0x0020; $middleUp = 0x0040
      $down = $left; $up = $leftUp
      if ($cmd.button -eq "right") { $down = $right; $up = $rightUp }
      elseif ($cmd.button -eq "middle") { $down = $middle; $up = $middleUp }
      Move-Pointer ([int]$cmd.x) ([int]$cmd.y)
      Start-Sleep -Milliseconds 20
      $count = 1
      if ($cmd.count) { $count = [Math]::Max(1, [int]$cmd.count) }
      for ($i = 0; $i -lt $count; $i++) {
        Send-Mouse ([uint32]$down)
        Start-Sleep -Milliseconds 30
        Send-Mouse ([uint32]$up)
        if ($i -lt $count - 1) { Start-Sleep -Milliseconds 70 }
      }
    }
    "drag" {
      Move-Pointer ([int]$cmd.from_x) ([int]$cmd.from_y)
      Start-Sleep -Milliseconds 20
      Send-Mouse ([uint32]0x0002)
      $steps = 10
      for ($i = 1; $i -le $steps; $i++) {
        $t = $i / $steps
        $x = [int]($cmd.from_x + ($cmd.to_x - $cmd.from_x) * $t)
        $y = [int]($cmd.from_y + ($cmd.to_y - $cmd.from_y) * $t)
        Move-Pointer $x $y
        Start-Sleep -Milliseconds 12
      }
      Send-Mouse ([uint32]0x0004)
    }
    "scroll" {
      if ($null -ne $cmd.x -and $null -ne $cmd.y) {
        Move-Pointer ([int]$cmd.x) ([int]$cmd.y)
        Start-Sleep -Milliseconds 15
      }
      $dy = 0; $dx = 0
      if ($cmd.dy) { $dy = [int]$cmd.dy }
      if ($cmd.dx) { $dx = [int]$cmd.dx }
      if ($dy -ne 0) { Send-Mouse ([uint32]0x0800) 0 0 (-1 * $dy * 120) }
      if ($dx -ne 0) { Send-Mouse ([uint32]0x01000) 0 0 ($dx * 120) }
    }
    "type" {
      if ($cmd.text) { [RevragNativeInput]::TypeUnicode([string]$cmd.text) }
    }
    "key" {
      $mods = New-Object System.Collections.Generic.List[uint16]
      $mains = @()
      foreach ($k in $cmd.keys) {
        foreach ($part in (([string]$k) -split '\+')) {
          $lower = $part.Trim().ToLower()
          if ($lower -eq "") { continue }
          $vk = [uint16](Key-Vk $lower)
          if ($vk -in @(0x10, 0x11, 0x12, 0x5B)) {
            [void]$mods.Add($vk)
          } else { $mains += $vk }
        }
      }
      if ($mains.Count -eq 0) { throw "No main key in chord" }
      foreach ($main in $mains) {
        [RevragNativeInput]::KeyChord($mods.ToArray(), [uint16]$main)
      }
    }
    "uia_list" {
      $lim = if ($cmd.limit) { [int]$cmd.limit } else { 48 }
      return [RevragUia]::Query("", $lim)
    }
    "uia_find" {
      $q = if ($cmd.target) { [string]$cmd.target } else { "" }
      $lim = if ($cmd.limit) { [int]$cmd.limit } else { 12 }
      return [RevragUia]::Query($q, $lim)
    }
    "grab_frame" {
      $w = if ($cmd.width) { [int]$cmd.width } else { 1280 }
      $h = if ($cmd.height) { [int]$cmd.height } else { 800 }
      $q = if ($cmd.quality) { [long]$cmd.quality } else { 62 }
      return [RevragCapture]::GrabJpegBase64($w, $h, $q)
    }
    default { throw "Unknown command $($cmd.cmd)" }
  }
  return $null
}

function Handle-Payload([string]$b64, [string]$id = "") {
  try {
    $json = Decode-Command $b64
    $cmd = $json | ConvertFrom-Json
    $data = Invoke-CommandObject $cmd
    $resp = @{ ok = $true }
    if ($id -ne "") { $resp["id"] = $id }
    if ($data -is [string]) { $resp["jpeg"] = $data }
    elseif ($null -ne $data) { $resp["hits"] = @($data) }
    return (ConvertTo-Json -Compress -Depth 4 $resp)
  } catch {
    if ($id -ne "") { return (ConvertTo-Json -Compress @{ id = $id; ok = $false; error = $_.Exception.Message }) }
    return (ConvertTo-Json -Compress @{ ok = $false; error = $_.Exception.Message })
  }
}

if ($Stream) {
  while ($null -ne ($line = [Console]::In.ReadLine())) {
    $trim = $line.Trim()
    if ($trim -eq "") { continue }
    $space = $trim.IndexOf(" ")
    if ($space -lt 0) {
      $id = $trim
      $b64 = ""
    } else {
      $id = $trim.Substring(0, $space)
      $b64 = $trim.Substring($space + 1)
    }
    [Console]::Out.WriteLine((Handle-Payload $b64 $id))
    [Console]::Out.Flush()
  }
} else {
  $result = Handle-Payload $Encoded
  Write-Output $result
  if ($result -match '"ok":false') { exit 1 }
}
