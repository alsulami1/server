<?php
$sub = $argv[1] ?? 'alice';
$aud = explode(',', $argv[2] ?? 'nextcloud-client');
$expOff = (int)($argv[3] ?? 3600);
$iss = 'http://127.0.0.1:9000';
$priv = openssl_pkey_get_private(file_get_contents('/tmp/oidc/priv.pem'));
function b64u($x){return rtrim(strtr(base64_encode($x),'+/','-_'),'=');}
$header = ['alg'=>'RS256','typ'=>'JWT','kid'=>'test-key-1'];
$now = time();
$payload = [
  'iss'=>$iss,'sub'=>$sub,
  'aud'=>(count($aud)===1 ? $aud[0] : array_values($aud)),
  'azp'=>'roundcube-client',
  'iat'=>$now,'nbf'=>$now,'exp'=>$now+$expOff,
  'preferred_username'=>$sub,'email'=>$sub.'@example.com',
  'scope'=>'openid profile email',
];
$si = b64u(json_encode($header)).'.'.b64u(json_encode($payload));
openssl_sign($si, $sig, $priv, OPENSSL_ALGO_SHA256);
echo $si.'.'.b64u($sig);
