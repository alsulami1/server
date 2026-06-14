<?php
$iss = 'http://127.0.0.1:9000';
$pub = openssl_pkey_get_public(file_get_contents('/tmp/oidc/pub.pem'));
$d = openssl_pkey_get_details($pub);
function b64u($x){return rtrim(strtr(base64_encode($x),'+/','-_'),'=');}
$jwks = ['keys'=>[[
  'kty'=>'RSA','use'=>'sig','alg'=>'RS256','kid'=>'test-key-1',
  'n'=>b64u($d['rsa']['n']),'e'=>b64u($d['rsa']['e']),
]]];
file_put_contents('/tmp/oidc/jwks.json', json_encode($jwks, JSON_PRETTY_PRINT));
$disco = [
  'issuer'=>$iss,
  'authorization_endpoint'=>$iss.'/authorize',
  'token_endpoint'=>$iss.'/token',
  'userinfo_endpoint'=>$iss.'/userinfo',
  'jwks_uri'=>$iss.'/jwks',
  'response_types_supported'=>['code','id_token','token id_token'],
  'subject_types_supported'=>['public'],
  'id_token_signing_alg_values_supported'=>['RS256'],
  'scopes_supported'=>['openid','profile','email'],
  'token_endpoint_auth_methods_supported'=>['client_secret_basic','client_secret_post'],
  'claims_supported'=>['sub','iss','aud','azp','exp','iat','preferred_username','email'],
];
file_put_contents('/tmp/oidc/openid-configuration.json', json_encode($disco, JSON_PRETTY_PRINT));
echo "wrote jwks.json + openid-configuration.json\n";
