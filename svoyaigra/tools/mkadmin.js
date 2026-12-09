// Публичный ключ ведущего из пароля (сам пароль в игру не попадает).
// node tools/mkadmin.js "пароль" [соль]   → строка для config.json: adminPub (и adminSalt)
const crypto=require('crypto'),path=require('path');const nacl=require(path.join(__dirname,'node_modules','tweetnacl'));
const pw=(process.argv[2]||'').normalize('NFKC').trim(),salt=process.argv[3]||('svoyaigra-'+crypto.randomBytes(4).toString('hex'));
if(!pw){console.log('Использование: node tools/mkadmin.js "пароль" [соль]');process.exit(1)}
const seed=crypto.pbkdf2Sync(pw,salt,120000,32,'sha256');const pub=Buffer.from(nacl.sign.keyPair.fromSeed(new Uint8Array(seed)).publicKey).toString('base64');
console.log(JSON.stringify({adminPub:pub,adminSalt:salt},null,2));
