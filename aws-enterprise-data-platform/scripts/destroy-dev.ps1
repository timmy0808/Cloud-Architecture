[CmdletBinding()]
param(
    [switch]$AutoApprove
)

$ErrorActionPreference = "Stop"

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$deploymentDirectory = Join-Path $repositoryRoot "environments\dev"
$destroyPlan = Join-Path $deploymentDirectory ".destroy.tfplan"

if (-not (Test-Path -LiteralPath (Join-Path $deploymentDirectory "main.tf"))) {
    throw "Expected Terraform deployment was not found at: $deploymentDirectory"
}

$terraformCommand = Get-Command terraform -ErrorAction SilentlyContinue
$terraformPath = if ($terraformCommand) { $terraformCommand.Source } else { $null }

if (-not $terraformCommand) {
    $wingetPackages = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    $terraformExecutable = Get-ChildItem `
        -Path $wingetPackages `
        -Directory `
        -Filter "Hashicorp.Terraform_*" `
        -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName "terraform.exe" } |
        Where-Object { Test-Path -LiteralPath $_ } |
        Select-Object -First 1

    if (-not $terraformExecutable) {
        throw "Terraform is not installed or is not available on PATH."
    }

    $terraformPath = $terraformExecutable
}

function Invoke-Terraform {
    param(
        [Parameter(Mandatory)]
        [string[]]$Arguments
    )

    & $terraformPath "-chdir=$deploymentDirectory" @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Terraform command failed: terraform $($Arguments -join ' ')"
    }
}

Write-Host "Deployment directory: $deploymentDirectory" -ForegroundColor Cyan

$awsCommand = Get-Command aws -ErrorAction SilentlyContinue
if ($awsCommand) {
    Write-Host "AWS identity used for destruction:" -ForegroundColor Cyan
    & aws sts get-caller-identity
    if ($LASTEXITCODE -ne 0) {
        throw "AWS authentication failed. No resources were changed."
    }
}
else {
    Write-Warning "AWS CLI was not found; Terraform will still validate its configured AWS credentials."
}

Invoke-Terraform -Arguments @("init", "-input=false")

$managedResources = & $terraformPath "-chdir=$deploymentDirectory" state list
if ($LASTEXITCODE -ne 0) {
    throw "Unable to read the Terraform state. No resources were changed."
}

if (-not $managedResources) {
    Write-Host "Terraform state is empty; there are no managed dev resources to destroy." -ForegroundColor Green
    return
}

Write-Host "Terraform-managed resources scheduled for destruction:" -ForegroundColor Yellow
$managedResources | ForEach-Object { Write-Host "  $_" }

if (-not $AutoApprove) {
    Write-Host ""
    Write-Host "This permanently destroys the AWS development environment and its data." -ForegroundColor Red
    $confirmation = Read-Host "Type DESTROY to continue"
    if ($confirmation -cne "DESTROY") {
        Write-Host "Cancelled. No resources were changed." -ForegroundColor Yellow
        return
    }
}

try {
    Invoke-Terraform -Arguments @(
        "plan",
        "-destroy",
        "-input=false",
        "-out=$destroyPlan"
    )

    Invoke-Terraform -Arguments @(
        "apply",
        "-input=false",
        $destroyPlan
    )
}
finally {
    if (Test-Path -LiteralPath $destroyPlan) {
        Remove-Item -LiteralPath $destroyPlan -Force
    }
}

$remainingResources = & $terraformPath "-chdir=$deploymentDirectory" state list
if ($LASTEXITCODE -ne 0) {
    throw "Destroy completed, but the final Terraform state check failed."
}

if ($remainingResources) {
    Write-Warning "Some Terraform-managed resources remain:"
    $remainingResources | ForEach-Object { Write-Warning "  $_" }
    throw "Teardown is incomplete. Review the Terraform and AWS console output."
}

Write-Host "Teardown complete. Terraform state contains no managed resources." -ForegroundColor Green
Write-Host "Check the AWS Billing dashboard and Resource Explorer for anything created outside this Terraform state." -ForegroundColor Cyan
