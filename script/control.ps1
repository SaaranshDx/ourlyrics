
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("seek", "play", "pause", "state", "next", "previous")]
    [string]$Command,

    [double]$Position = 0
)

$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Runtime.WindowsRuntime

function Await-WinRT($operation, $resultType) {
    $method = [System.WindowsRuntimeSystemExtensions].GetMethods() |
        Where-Object {
            $_.Name -eq "AsTask" -and
            $_.GetParameters().Count -eq 1 -and
            $_.GetParameters()[0].ParameterType.Name -eq "IAsyncOperation``1"
        } |
        Select-Object -First 1

    if ($null -eq $method) {
        throw "WinRT AsTask method not found."
    }

    $task = $method.MakeGenericMethod($resultType).Invoke(
        $null, @($operation)
    )

    $task.Wait()
    return $task.Result
}

function Respond($data) {
    $data | ConvertTo-Json -Depth 5 -Compress
}

try {
    $managerType = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]

    $sessionManager = Await-WinRT `
        $managerType::RequestAsync() `
        ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])

    $session = $sessionManager.GetCurrentSession()

    if ($null -eq $session) {
        throw "No active media session found."
    }

    $result = $null

    switch ($Command) {
        "state" {
            $media = Await-WinRT `
                $session.TryGetMediaPropertiesAsync() `
                ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])

            $playback = $session.GetPlaybackInfo()
            $timeline = $session.GetTimelineProperties()

            $result = @{
                success = $true
                command = "state"
                track = @{
                    title = $media.Title
                    artist = $media.Artist
                    album = $media.AlbumTitle
                }
                playback = @{
                    status = $playback.PlaybackStatus.ToString()
                    position = $timeline.Position.TotalSeconds
                    duration = $timeline.EndTime.TotalSeconds
                }
                source = $session.SourceAppUserModelId
            }
        }

        "play" {
            $success = Await-WinRT $session.TryPlayAsync() ([bool])
            $result = @{ success = $success; command = "play" }
        }

        "pause" {
            $success = Await-WinRT $session.TryPauseAsync() ([bool])
            $result = @{ success = $success; command = "pause" }
        }

        "next" {
            $success = Await-WinRT $session.TrySkipNextAsync() ([bool])
            $result = @{ success = $success; command = "next" }
        }

        "previous" {
            $success = Await-WinRT $session.TrySkipPreviousAsync() ([bool])
            $result = @{ success = $success; command = "previous" }
        }

        "seek" {
            if ($Position -lt 0) {
                throw "Position cannot be negative."
            }

            $timeline = $session.GetTimelineProperties()

            if ($Position -gt $timeline.EndTime.TotalSeconds) {
                throw "Position exceeds track duration."
            }

            $ticks = [long][TimeSpan]::FromSeconds($Position).Ticks

            $success = Await-WinRT `
                $session.TryChangePlaybackPositionAsync($ticks) `
                ([bool])

            $result = @{
                success = $success
                command = "seek"
                position = $Position
            }
        }
    }

    Respond $result
}
catch {
    Respond @{
        success = $false
        error = $_.Exception.Message
        command = $Command
    }
    exit 1
}
