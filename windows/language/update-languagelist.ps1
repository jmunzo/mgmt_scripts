# Populates language bar / list for current user
# Implement as GPO Login Script

$LangList = Get-WinUserLanguageList
foreach ($Lang in $LangList) {
    $imeTIP = switch ($Lang.LanguageTag) {
        "zh-Hans-CN" { '0804:{81D4E9C9-1D3B-41BC-9E6C-4B40BF79E35E}{FA550B04-5AD7-411F-A5AC-CA038EC515D7}' }
        "ja" { '0411:{03B5835F-F03C-411B-9CE2-AA23E1171E36}{A76C93D9-5523-4E90-AAFA-4DB112F9AC76}' }
        "ko" { '0412:{A028AE76-01B1-46C2-99C4-ACD9858AE02F}{B5FE1F02-D5F2-4445-9C03-C568F23C99A1}' }
        "zh-Hant-TW" { '0404:{B115690A-EA02-48D5-A231-E3578D2FDF80}{B2F9C502-1742-11D4-9790-0080C882687E}' }
    }
    if ($imeTIP -and ($Lang.InputMethodTips -notcontains $imeTIP)) {
        $Lang.InputMethodTips.Add($imeTIP)
    }
}
Set-WinUserLanguageList -LanguageList $LangList -Force
