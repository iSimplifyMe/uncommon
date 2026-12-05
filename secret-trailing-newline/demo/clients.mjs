// What does each Node client do with a header value that ends in a newline or a space?
//   node clients.mjs http://127.0.0.1:PORT/
import http from "node:http";

const url = process.argv[2];
const cases = {
  "clean": "s3cret-value",
  "value + \\n": "s3cret-value\n",
  "value + \\r\\n": "s3cret-value\r\n",
  "value + space": "s3cret-value ",
};
const oneLine = (s) => String(s).replace(/\s+/g, " ").slice(0, 70);

for (const [name, value] of Object.entries(cases)) {
  try {
    const r = await fetch(url, { headers: { "X-Secret": value } });
    console.log(`node fetch        | ${name.padEnd(14)} | HTTP ${r.status} | ${(await r.text()).trim()}`);
  } catch (e) {
    console.log(`node fetch        | ${name.padEnd(14)} | THROWS ${e.name}: ${oneLine(e.message)}`);
  }
}

for (const [name, value] of Object.entries(cases)) {
  await new Promise((done) => {
    try {
      const req = http.request(url, { headers: { "X-Secret": value } }, (res) => {
        let body = "";
        res.on("data", (c) => (body += c));
        res.on("end", () => {
          console.log(`node http.request | ${name.padEnd(14)} | HTTP ${res.statusCode} | ${body.trim()}`);
          done();
        });
      });
      req.on("error", (e) => {
        console.log(`node http.request | ${name.padEnd(14)} | ERROR ${e.code || e.name}`);
        done();
      });
      req.end();
    } catch (e) {
      console.log(`node http.request | ${name.padEnd(14)} | THROWS ${e.code || e.name}: ${oneLine(e.message)}`);
      done();
    }
  });
}
