import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";
import { resolve } from "node:path";
import { inspectModel } from "../tools3d/inspect.mjs";

export default function modelTools(pi: ExtensionAPI) {
  pi.registerTool({
    name: "inspect_model", label: "Проверить модель",
    description: "Размер локального файла, статистика OBJ или структура GLB без загрузки бинарной геометрии.",
    parameters: Type.Object({ path: Type.String() }),
    async execute(_id, args, signal, _update, ctx) {
      const result = await inspectModel(resolve(ctx.cwd, args.path), signal);
      return {content: [{type: "text", text: JSON.stringify(result)}], details: result};
    },
  });
}
