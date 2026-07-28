import CDP from 'chrome-remote-interface';

const client = await CDP({ port: 9223 });
const { Log, Page, Runtime } = client;

Runtime.exceptionThrown((event) =>
  console.log('EXCEPTION', JSON.stringify(event, null, 2)),
);
Runtime.consoleAPICalled((event) =>
  console.log('CONSOLE', JSON.stringify(event, null, 2)),
);

await Promise.all([Runtime.enable(), Page.enable(), Log.enable()]);
await Page.navigate({ url: 'http://localhost:8765' });
await new Promise((resolve) => setTimeout(resolve, 30000));
await client.close();
