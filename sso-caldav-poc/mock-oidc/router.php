<?php
$p = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
header('Content-Type: application/json');
if ($p === '/.well-known/openid-configuration') { readfile('/tmp/oidc/openid-configuration.json'); return true; }
if ($p === '/jwks') { readfile('/tmp/oidc/jwks.json'); return true; }
http_response_code(404); echo json_encode(['error'=>'not_found','path'=>$p]); return true;
