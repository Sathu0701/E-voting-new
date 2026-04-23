param(
  [int]$Length = 48
)

function New-RandomBase64Url([int]$bytes) {
  $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  $data = New-Object byte[] $bytes
  $rng.GetBytes($data)
  $b64 = [Convert]::ToBase64String($data)
  # base64url
  $b64 = $b64.Replace('+','-').Replace('/','_').TrimEnd('=')
  return $b64
}

$bytes = [Math]::Ceiling($Length * 0.75)
$secret = New-RandomBase64Url -bytes $bytes
Write-Output "Generated secret (base64url): $secret"
Write-Output ""
Write-Output "Suggested Firebase config commands:"
Write-Output "firebase functions:config:set app.voter_secret=\"$secret\""
Write-Output "firebase functions:config:set app.bootstrap_secret=\"$secret\""
