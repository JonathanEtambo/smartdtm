import { createGateway } from './gateway.js';
const port = Number(process.env.PORT ?? 8081);
createGateway({ port });
console.log(`CHBP realtime gateway listening on :${port}`);
