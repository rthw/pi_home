/**
 * Свежий код профиля: подтягивает клон pi_home при старте сессии.
 *
 * Профили, кроме oleg, стоят в pi по локальному пути из клона `~/.local/share/pi_home/repo`
 * (pi ставит git-пакет только из корня репозитория, а профиль — подпапка). `pi update` такой пакет не обновляет,
 * поэтому раз в сутки при старте тянем клон сами: `git fetch` + `checkout`. Новый код подхватится на следующем запуске.
 * Профиль oleg — обычный git-пакет, его обновляет сам pi, расширение для него ничего не делает.
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { execFile } from "node:child_process";
import { existsSync, mkdirSync, realpathSync, statSync, utimesSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import path from "node:path";
import { promisify } from "node:util";

const run = promisify(execFile);

/** Каталог клона, если этот файл лежит внутри него; иначе undefined (профиль oleg, разработка). */
export function cloneRoot(file: string, env: NodeJS.ProcessEnv = process.env): string | undefined {
	const clone = env.PI_HOME_CODE_DIR || path.join(homedir(), ".local", "share", "pi_home", "repo");
	let real: string;
	let realClone: string;
	try {
		real = realpathSync(file);
		realClone = realpathSync(clone);
	} catch {
		return undefined;
	}
	const rel = path.relative(realClone, real);
	return rel && !rel.startsWith("..") && !path.isAbsolute(rel) ? realClone : undefined;
}

/** Не чаще раза в сутки. Отметка — mtime файла `.last_update` внутри .git клона. */
export function dueNow(stamp: string, now = Date.now(), everyMs = 24 * 3600 * 1000): boolean {
	try {
		return now - statSync(stamp).mtimeMs >= everyMs;
	} catch {
		return true;
	}
}

export async function updateClone(root: string, ref = "main"): Promise<string> {
	const git = (...args: string[]) => run("git", ["-C", root, ...args], { timeout: 60_000 });
	await git("fetch", "-q", "origin", ref);
	const { stdout: head } = await git("rev-parse", "HEAD");
	const { stdout: next } = await git("rev-parse", "FETCH_HEAD");
	if (head.trim() === next.trim()) return "актуально";
	await git("checkout", "-q", "-f", "FETCH_HEAD");
	return `обновлено до ${next.trim().slice(0, 7)}`;
}

export default function piHomeUpdate(pi: ExtensionAPI) {
	pi.on("session_start", async (_event, ctx) => {
		const root = cloneRoot(import.meta.filename);
		if (!root) return;
		const stamp = path.join(root, ".git", "pi_home_last_update");
		if (!dueNow(stamp)) return;
		try {
			mkdirSync(path.dirname(stamp), { recursive: true });
			if (!existsSync(stamp)) writeFileSync(stamp, "");
			const t = new Date();
			utimesSync(stamp, t, t); // отметка до сети: без интернета не переспрашиваем на каждом старте
			const ref = process.env.PI_HOME_REF || "main";
			const result = await updateClone(root, ref);
			if (result !== "актуально" && ctx.hasUI) ctx.ui.notify(`Помощник: код ${result}. Изменения подхватятся при следующем запуске.`, "info");
		} catch {
			/* нет сети — не страшно, попробуем завтра */
		}
	});
}
