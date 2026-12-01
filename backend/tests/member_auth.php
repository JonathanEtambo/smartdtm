<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';

$db=new PDO('sqlite::memory:');$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->sqliteCreateFunction('UTC_TIMESTAMP',static fn():string=>gmdate('Y-m-d H:i:s'));
$db->exec('CREATE TABLE smartdtm_members(id INTEGER PRIMARY KEY AUTOINCREMENT,tenant_id INTEGER,email TEXT,display_name TEXT,password_hash TEXT,status TEXT,thoughts_role TEXT DEFAULT "member",thoughts_publish_enabled INTEGER DEFAULT 0,UNIQUE(tenant_id,email));
CREATE TABLE smartdtm_member_tokens(id INTEGER PRIMARY KEY AUTOINCREMENT,member_id INTEGER,token_hash TEXT,expires_at TEXT,revoked_at TEXT);');
$auth=new Chbp\Services\MemberAuthService($db);
$created=$auth->register(1,'User@Example.test','a-long-test-password-123','Jean Test');
if(!$auth->authenticate(1,$created['access_token'])||$auth->authenticate(2,$created['access_token']))throw new RuntimeException('Member tenant isolation failed');
try{$auth->login(1,'user@example.test','wrong-password');throw new RuntimeException('Wrong password accepted');}
catch(DomainException){}
$login=$auth->login(1,'user@example.test','a-long-test-password-123');
if(!$auth->authenticate(1,$login['access_token']))throw new RuntimeException('Login token missing');
$auth->updateProfile(1,1,'Jean Modifié');
if($auth->authenticate(1,$login['access_token'])['display_name']!=='Jean Modifié')throw new RuntimeException('Profile update failed');
$auth->changePassword(1,1,'a-long-test-password-123','another-long-password-456',$login['access_token']);
try{$auth->login(1,'user@example.test','a-long-test-password-123');throw new RuntimeException('Old password accepted');}catch(DomainException){}
$auth->login(1,'user@example.test','another-long-password-456');
$auth->revoke(1,$login['access_token']);
if($auth->authenticate(1,$login['access_token']))throw new RuntimeException('Revoked token still valid');
$tokenCount=(int)$db->query('SELECT COUNT(*) FROM smartdtm_member_tokens')->fetchColumn();
$pastor=$auth->createByAdmin(1,'pastor@example.test','temporary-password-123','Pasteur Test','pastor',true);
$row=$db->query('SELECT thoughts_role,thoughts_publish_enabled FROM smartdtm_members WHERE id='.(int)$pastor)->fetch(PDO::FETCH_ASSOC);
if($row['thoughts_role']!=='pastor'||(int)$row['thoughts_publish_enabled']!==1||(int)$db->query('SELECT COUNT(*) FROM smartdtm_member_tokens')->fetchColumn()!==$tokenCount)throw new RuntimeException('Admin-created member role or token failure');
$pastorLogin=$auth->login(1,'pastor@example.test','temporary-password-123');
if(!$auth->authenticate(1,$pastorLogin['access_token'])||$auth->authenticate(2,$pastorLogin['access_token']))throw new RuntimeException('Admin-created member login isolation failed');
$ordinary=$auth->createByAdmin(1,'ordinary@example.test','temporary-password-456','Membre Test','member',true);
if((int)$db->query('SELECT thoughts_publish_enabled FROM smartdtm_members WHERE id='.(int)$ordinary)->fetchColumn()!==0)throw new RuntimeException('Ordinary member elevated');
echo "member_auth: register, profile, password, tenant scope, revocation and admin creation OK\n";
