<?php
declare(strict_types=1);
use Chbp\Services\Database;
use Chbp\Validation\Validator;

if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
$config=require dirname(__DIR__).'/bootstrap/app.php';
$email=trim((string)readline('E-mail: '));$name=trim((string)readline('Nom complet: '));$tenant=max(1,(int)readline('Tenant ID [1]: '));
fwrite(STDOUT,'Mot de passe: ');$password=trim((string)fgets(STDIN));
if(!Validator::email($email)||!Validator::password($password)){fwrite(STDERR,"E-mail ou mot de passe invalide (8 caractères, majuscule, minuscule, chiffre).\n");exit(1);}
$db=Database::connect($config);$stmt=$db->prepare('INSERT INTO users(tenant_id,email,password_hash,role,full_name,status,must_change_password) VALUES(:tenant,:email,:hash,"super_admin",:name,"active",0)');$stmt->execute(['tenant'=>$tenant,'email'=>mb_strtolower($email),'hash'=>password_hash($password,PASSWORD_DEFAULT),'name'=>$name]);fwrite(STDOUT,"Administrateur créé.\n");
