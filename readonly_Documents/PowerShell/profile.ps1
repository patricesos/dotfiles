if (!(Test-Path -Path $PROFILE)) {
    New-Item -ItemType File -Path $PROFILE -Force
}


function KmsActivate { irm https://get.activated.win | iex }

function phone {
  adb tcpip 5555
  adb connect 198.162.1.94
  scrcpy --video-codec=h265 --max-size=1920 --max-fps=60 --keyboard=uhid $args
}

function emacs {
  emacsclient -nca "" $args
}

function doom {
    ~/.config/emacs/bin/doom.ps1 @args
}

function doom-readd { chezmoi add ~/.config/doom/ }

function install-doom {
    scoop install emacs
    git clone --depth 1 https://github.com/doomemacs/doomemacs ~/.config/emacs
    ~/.config/emacs/bin/doom.ps1 install
}

New-Alias vi nvim
function install-komorebi { scoop install komorebi whkd autohotkey }

function ll { eza -axl --icons=always --group-directories-first }

hugo completion powershell | Out-String | Invoke-Expression
function github { githubdesktop . }
function lg { lazygit . }
function pw { pwsh -nol }
function ip { ipconfig }
function moho {
    C:\Program` Files\Moho` 14\Moho.exe @arg
}

function setup-lazyvim { git clone https://github.com/LazyVim/starter $env:LOCALAPPDATA\nvim && Remove-Item $env:LOCALAPPDATA\nvim\.git -Recurse -Force }
function backup-lazyvim { Move-Item $env:LOCALAPPDATA\nvim $env:LOCALAPPDATA\nvim.bak && Move-Item $env:LOCALAPPDATA\nvim-data $env:LOCALAPPDATA\nvim-data.bak }
function remove-lazyvim { rm -rf $env:LOCALAPPDATA\nvim $env:LOCALAPPDATA\nvim.bak && rm -rf $env:LOCALAPPDATA\nvim-data $env:LOCALAPPDATA\nvim-data.bak }

function env { .\.venv\Scripts\Activate.ps1 }
function lz { $env:NVIM_APPNAME = "lazy"; nvim }
function anime { viu anilist }
function mpv-edit { nvim "F:\software\mpv\portable_config" }
function SymLink {
    param ( $Target, $Path )
    New-Item -ItemType SymbolicLink -Path $Path -Target $Target
}

function c. { code . }
function ex { explorer . }
function ex. { explorer . }

function bilibili {
    $filename = "%(playlist)s/%(playlist_index)03d - %(title)s.%(ext)s"
    yt-dlp -o $env:userprofile/downloads/video/bilibili/$filename -f "100026+30216/30077+30232/30080+30232/ba+bv" $args -t mp4
}

function audio {
    yt-dlp -o $env:userprofile/downloads/music/"%(title)s.%(ext)s" -x --audio-format mp3 $args
}

function hd {
    yt-dlp -o $env:userprofile/downloads/video/"%(title)s.%(ext)s" -f "140+136" $args -t mp4
}

function fhd {
    yt-dlp -o $env:userprofile/downloads/video/"%(title)s.%(ext)s" -f "140+137" $args -t mp4
}

function insta {
    yt-dlp -o $env:userprofile/downloads/video/"%(title)s.%(ext)s" -f "ba+bv" $args --cookies-from-browser firefox -t mp4
}

function yt {
    yt-dlp -o $env:userprofile/downloads/video/"%(title)s.%(ext)s" -f "ba+bv" $args -t mp4
}

function video {
    yt-dlp -o $env:userprofile/downloads/video/"%(title)s.%(ext)s" -f "ba+bv" $args -t mp4
}

function global {
    $globalVenvPath = "$HOME/.global-venv"
    if (Test-Path $globalVenvPath) {
        & "$globalVenvPath/Scripts/Activate.ps1"
    }
    else {
        Write-Output "No virtual environment found in .venv or ~/.global-venv"
    }
}

function gaffer-edit {
    nvim f:/software/gaffer/gaffer.bat
}

function bt {
    param($opt)
    beet im $opt
}

# Chezmoi aliases
function ce { nvim ~/.local/share/chezmoi/}
function cu { chezmoi update }
function ca { chezmoi -v apply }
function ccd { chezmoi cd }

# Docker
function DockerComposeUp { docker compose up -d }
function DockerComposeDown { docker compose down }
function DockerComposeFile {
    param($file)
    docker compose -f $file up -d
}

function GafferDebug {
    param (
        [Parameter(Mandatory = $true)]
        [string]$gaffer,
        [string]$run
    )
    $env:GAFFER_DEBUG = 1
    if ($run) {
        & $gaffer $run
    }
    else {
        & $gaffer
    }
}

