$ErrorActionPreference = "Stop"
$script = Join-Path $PSScriptRoot "test_whisperwell.lua"

function Get-LuaVersionText([string]$exe) {
    $output = & $exe -e "if type(jit)=='table' then io.write('LuaJIT') else io.write(_VERSION) end"
    if ($LASTEXITCODE -ne 0) {
        return $null
    }
    return "$output".Trim()
}

$found = $null
foreach ($name in @("lua5.1", "luajit", "lua")) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if (-not $cmd) {
        continue
    }
    $text = Get-LuaVersionText $cmd.Source
    if ($text -eq "Lua 5.1" -or $text -eq "LuaJIT") {
        $found = $cmd.Source
        break
    }
    Write-Host "$($cmd.Source) is $text, which is not Lua 5.1 or LuaJIT."
}

if (-not $found) {
    Write-Host "Whisperwell tests need Lua 5.1 or LuaJIT on PATH. Stock Lua 5.4 is the wrong language."
    exit 1
}

& $found $script
exit $LASTEXITCODE
