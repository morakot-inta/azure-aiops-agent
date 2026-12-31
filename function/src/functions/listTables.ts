import { app, InvocationContext } from "@azure/functions";
import { DefaultAzureCredential } from "@azure/identity";

const credential = new DefaultAzureCredential();

// Lists table names via the ARM tables API (the query API cannot run 'show tables').
export async function listTables(_toolArguments: unknown, context: InvocationContext): Promise<string> {
  const resourceId = process.env.LOG_WORKSPACE_RESOURCE_ID ?? "";
  const m = resourceId.match(
    /\/subscriptions\/([^/]+)\/resourceGroups\/([^/]+)\/providers\/Microsoft\.OperationalInsights\/workspaces\/([^/]+)/i
  );
  if (!m) {
    return JSON.stringify({ error: "LOG_WORKSPACE_RESOURCE_ID is not configured or malformed" });
  }
  const [, subscriptionId, resourceGroup, workspaceName] = m;

  try {
    const token = await credential.getToken("https://management.azure.com/.default");
    const url =
      `https://management.azure.com/subscriptions/${subscriptionId}/resourceGroups/${resourceGroup}` +
      `/providers/Microsoft.OperationalInsights/workspaces/${workspaceName}/tables?api-version=2022-10-01`;
    const resp = await fetch(url, { headers: { Authorization: `Bearer ${token?.token}` } });
    if (!resp.ok) {
      return JSON.stringify({ error: `ARM tables API returned ${resp.status}`, body: await resp.text() });
    }
    const body = (await resp.json()) as { value?: Array<{ name: string }> };
    const tables = (body.value ?? []).map((t) => t.name).sort();
    context.log(`list_tables: ${tables.length} tables`);
    return JSON.stringify({ workspace: workspaceName, tableCount: tables.length, tables });
  } catch (e) {
    return JSON.stringify({ error: String(e) });
  }
}

app.mcpTool("list_tables", {
  toolName: "list_tables",
  description:
    "List the table names available in the Log Analytics workspace. Call this before writing KQL " +
    "when unsure about the schema. Common App Insights tables: AppTraces, AppExceptions, AppRequests, AppDependencies.",
  toolProperties: {},
  handler: listTables,
});
