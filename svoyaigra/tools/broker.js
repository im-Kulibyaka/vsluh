// Локальный MQTT-брокер для ручной проверки пульта без интернета: node tools/broker.js [порт]
// затем откройте игру с ?broker=ws://localhost:1884 (пульт получит адрес из QR-кода)
const path=require('path');const aedes=require(path.join(__dirname,'node_modules','aedes'))();const ws=require(path.join(__dirname,'node_modules','websocket-stream'));
const port=+process.argv[2]||1884;const srv=require('http').createServer();ws.createServer({server:srv},aedes.handle);srv.listen(port,()=>console.log('брокер: ws://localhost:'+port));
