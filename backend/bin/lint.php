<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}$iterator=new RecursiveIteratorIterator(new RecursiveDirectoryIterator(dirname(__DIR__),FilesystemIterator::SKIP_DOTS));$failed=0;foreach($iterator as $file){if($file->getExtension()!=='php')continue;$command=escapeshellarg(PHP_BINARY).' -l '.escapeshellarg($file->getPathname());exec($command,$output,$code);echo($code===0?'OK  ':'FAIL').' '.$file->getPathname()."\n";if($code!==0)$failed++;$output=[];}exit($failed?1:0);
