<?php
// Minimal router so PHP's built-in server can run Nextcloud's front controllers
// (index.php, remote.php, ocs/*) with correct SCRIPT_NAME + PATH_INFO.
$root = '/home/user/server';
$decoded = rawurldecode(parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH));

// Serve real static files (js/css/img/svg/etc.) directly, but never .php and never dirs
$real = realpath($root . $decoded);
if ($decoded !== '/' && $real && strpos($real, $root) === 0 && is_file($real)
        && !preg_match('#\.php(/|$)#', $decoded)) {
    return false;
}

if (preg_match('#^(/(?:index|remote|public|status|cron)\.php|/ocs/v[12]\.php|/ocs-provider/index\.php)(/.*)?$#', $decoded, $m)) {
    $script   = $m[1];
    $pathinfo = $m[2] ?? '';
} else {
    $script   = '/index.php';
    $pathinfo = $decoded;
}

$_SERVER['SCRIPT_NAME']     = $script;
$_SERVER['SCRIPT_FILENAME'] = $root . $script;
$_SERVER['PHP_SELF']        = $script . $pathinfo;
$_SERVER['PATH_INFO']       = $pathinfo;
$_SERVER['DOCUMENT_ROOT']   = $root;
chdir($root);
require $root . $script;
return true;
