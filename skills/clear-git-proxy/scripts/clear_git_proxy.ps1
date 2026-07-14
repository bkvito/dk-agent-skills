[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# 这些键是本 Skill 唯一允许修改的配置项；使用固定白名单可避免误删其他 Git 或系统代理配置。
$proxyKeys = @('http.proxy', 'https.proxy')

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw '未找到 git 命令，请先安装 Git 或将其加入 PATH。'
}

# 记录每个键清理前是否存在，用于反馈实际修改范围；只记录数量，不输出可能含凭据的代理地址。
$beforeCounts = @{}

foreach ($proxyKey in $proxyKeys) {
    # Git 在键不存在时返回非零退出码，因此只把标准输出转换为数组，并单独判断是否存在配置值。
    $configuredValues = @(& git config --global --get-all $proxyKey 2>$null)
    $beforeCounts[$proxyKey] = $configuredValues.Count

    if ($configuredValues.Count -eq 0) {
        continue
    }

    & git config --global --unset-all $proxyKey
    if ($LASTEXITCODE -ne 0) {
        throw "清除 Git 全局配置 $proxyKey 失败，git 退出码为 $LASTEXITCODE。"
    }
}

# 再次读取目标键以验证最终状态；验证可防止配置文件异常或 Git 写入失败被误报为成功。
$remainingKeys = @()

foreach ($proxyKey in $proxyKeys) {
    $remainingValues = @(& git config --global --get-all $proxyKey 2>$null)
    if ($remainingValues.Count -gt 0) {
        $remainingKeys += $proxyKey
    }
}

if ($remainingKeys.Count -gt 0) {
    throw "清理后仍存在 Git 全局代理配置：$($remainingKeys -join ', ')"
}

# 输出键名和原有值数量，既能说明清理结果，也避免把代理地址中的敏感信息写入日志。
foreach ($proxyKey in $proxyKeys) {
    if ($beforeCounts[$proxyKey] -gt 0) {
        Write-Output "已清除 $proxyKey（原有值数量：$($beforeCounts[$proxyKey])）"
    }
    else {
        Write-Output "$proxyKey 原本未配置"
    }
}

Write-Output 'Git 全局 HTTP/HTTPS 代理清理并验证完成。'
