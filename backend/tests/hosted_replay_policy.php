<?php
declare(strict_types=1);

require_once dirname(__DIR__).'/app/Repositories/ContentRepository.php';
require_once dirname(__DIR__).'/app/Services/HostedMediaPolicy.php';

$publicRoot=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-policy-'.bin2hex(random_bytes(6));
$mediaDir=$publicRoot.'/uploads/replays/1';mkdir($mediaDir,0755,true);
file_put_contents($mediaDir.'/a.mp4','catalogue fixture');
$_ENV['SMARTDTM_VIDEO_PUBLIC_ROOT']=$publicRoot;
register_shutdown_function(static function()use($publicRoot,$mediaDir):void {unlink($mediaDir.'/a.mp4');rmdir($mediaDir);rmdir($publicRoot.'/uploads/replays');rmdir($publicRoot.'/uploads');rmdir($publicRoot);});

$repository = (new ReflectionClass(Chbp\Repositories\ContentRepository::class))
    ->newInstanceWithoutConstructor();
$check = new ReflectionMethod(Chbp\Repositories\ContentRepository::class, 'isHostedReplay');

$cases = [
    [['video_type'=>'mp4','video_url'=>'https://live.fermekilo6.com/uploads/replays/a.mp4'], true],
    [['video_type'=>'hls','video_url'=>'https://live.fermekilo6.com/stream/a.m3u8'], true],
    [['tenant_id'=>1,'video_type'=>'mp4','video_url'=>'/uploads/replays/1/a.mp4'], true],
    [['tenant_id'=>1,'video_type'=>'mp4','video_url'=>'uploads/replays/1/a.mp4'], true],
    [['tenant_id'=>1,'video_type'=>'mp4','video_url'=>'/uploads/replays/2/a.mp4'], false],
    [['video_type'=>'mp4','video_url'=>'https://www.youtube.com/watch?v=abc'], false],
    [['video_type'=>'mp4','video_url'=>'https://live.fermekilo6.com.evil.test/a.mp4'], false],
    [['video_type'=>'mp4','video_url'=>'https://elsewhere.test/a.mp4'], false],
    [['video_type'=>'hls','video_url'=>'https://live.fermekilo6.com/a.mp4'], false],
];
foreach ($cases as $index => [$row, $expected]) {
    if ($check->invoke($repository, $row) !== $expected) {
        fwrite(STDERR, "FAIL hosted replay policy case $index\n");
        exit(1);
    }
}
echo "PASS hosted replay URL policy\n";
$policy=new Chbp\Services\HostedMediaPolicy('https://live.fermekilo6.com',dirname(__DIR__).'/public');
if($policy->type('https://live.fermekilo6.com/original.mp4',1)!=='mp4'
    ||$policy->type('/uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4',1)!=='mp4'
    ||$policy->type('uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4',1)!=='mp4'
    ||$policy->type('https://youtube.com/archive.mp4',1)!==null
    ||$policy->type('https://live.fermekilo6.com.evil.test/archive.mp4',1)!==null
    ||$policy->type('/uploads/replays/2/2026/11/'.str_repeat('a',40).'.mp4',1)!==null) {
    throw new RuntimeException('Admin source policy failed');
}
echo "PASS admin hosted media policy\n";
