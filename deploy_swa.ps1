param(
    [string]$DeploymentToken = $env:SWA_CLI_DEPLOYMENT_TOKEN,
    [string]$AppName = "startjameis",
    [string]$ResourceGroup = "AaronG",
    [string]$Location = "eastus2"
)

$ErrorActionPreference = "Stop"

if (-not $DeploymentToken -and $AppName -and $ResourceGroup) {
    Write-Host "Checking/creating Azure Static Web App '$AppName' in resource group '$ResourceGroup' ($Location)..."
    az staticwebapp show --name $AppName --resource-group $ResourceGroup 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
        az staticwebapp create --name $AppName --resource-group $ResourceGroup --location $Location --sku Free | Out-Null
    }
    $DeploymentToken = az staticwebapp secrets list --name $AppName --resource-group $ResourceGroup --query "properties.apiKey" -o tsv
}

if (-not $DeploymentToken) {
    Write-Error "Provide either -DeploymentToken '<token>' OR -AppName '<name>' -ResourceGroup '<rg>'."
    exit 1
}

$StageDir = Join-Path ([System.IO.Path]::GetTempPath()) ("swa-stage-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $StageDir | Out-Null

try {
    Get-ChildItem -Path $PSScriptRoot -Force |
        Where-Object { $_.Name -notin @('.git', 'node_modules', '.gitignore') -and $_.Extension -ne '.ps1' } |
        Copy-Item -Destination $StageDir -Recurse -Force

    Write-Host "Deploying '$AppName' to Azure Static Web Apps (production)..."
    swa deploy $StageDir --deployment-token $DeploymentToken --env production
}
finally {
    if (Test-Path $StageDir) {
        Remove-Item -Path $StageDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
