// Расширение-пробник для scripts/check_profiles.sh: при старте сессии пишет в файл $PROBE_OUT
// список тулов и навыков, которые pi увидел. Само ничего не регистрирует.
import { writeFileSync } from "node:fs";

export default function (pi: any) {
	pi.on("session_start", async () => {
		const tools = pi.getAllTools().map((t: any) => t.name).sort();
		const skills = pi.getCommands().filter((c: any) => c.name.startsWith("skill:")).map((c: any) => c.name.slice(6)).sort();
		writeFileSync(process.env.PROBE_OUT!, JSON.stringify({ tools, skills }));
	});
}
