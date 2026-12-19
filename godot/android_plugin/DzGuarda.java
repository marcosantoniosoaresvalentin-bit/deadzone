package com.deadzone.guarda;

import android.app.Activity;
import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.content.pm.InstallSourceInfo;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.content.pm.SigningInfo;
import android.os.Build;
import android.os.Debug;
import android.util.Log;

import androidx.annotation.NonNull;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;
import java.lang.reflect.Method;
import java.security.MessageDigest;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * Anti-trapaça do aparelho: examina o próprio processo do jogo e o celular numa linha de fundo e devolve um
 * relatório (JSON) ao jogo, que decide o que fazer (scripts/guarda.gd). Não lê nada pessoal: só o que denuncia
 * ferramenta de trapaça (Frida, Xposed, Substrate, depurador), aplicativo do jogo modificado, espaço virtual,
 * aplicativo de trapaça instalado, root e emulador.
 *
 * No GDScript: Engine.get_singleton("DzGuarda")
 *   examinar(pacotes)  -> sinal "examinou"(json)   pacotes: nomes separados por vírgula (os do <queries> do manifesto)
 */
public class DzGuarda extends GodotPlugin {
	private static final String TAG = "DzGuarda";
	private static final int MAX = 24;                 // itens de cada lista: o relatório fica pequeno
	private static final int MAX_LINHA = 160;
	// pedaços de caminho que denunciam ferramenta ou gancho carregado DENTRO do processo do jogo
	private static final String[] NOS_MAPAS = {"frida", "gadget", "gum-js", "linjector", "substrate", "xposed", "lspd",
			"lsposed", "edxp", "sandhook", "riru", "zygisk", "magisk", "/data/local/tmp"};
	// nomes de linhas de execução que só ferramentas de injeção criam
	private static final String[] NAS_LINHAS = {"gum-js-loop", "gmain", "gdbus", "frida", "pool-frida", "linjector"};
	// bibliotecas de outros aplicativos que o próprio Android carrega em qualquer jogo (não é espaço virtual)
	private static final String[] DE_FORA_OK = {"com.google.android.gms", "com.google.android.webview",
			"com.android.webview", "com.android.chrome", "com.chrome.", "com.google.android.trichromelibrary",
			"com.google.android.gsf", "gpudriver", "gpu_driver", "com.google.android.ext.services"};
	private static final String[] SU = {"/system/bin/su", "/system/xbin/su", "/sbin/su", "/su/bin/su", "/system/su",
			"/system/bin/.ext/.su", "/system/usr/we-need-root/su-backup", "/system/xbin/daemonsu", "/data/local/su",
			"/data/local/bin/su", "/data/local/xbin/su", "/system/sbin/su", "/vendor/bin/su", "/cache/su",
			"/system/app/Superuser.apk", "/system/app/SuperSU.apk", "/sbin/magisk", "/system/bin/magisk",
			"/data/adb/magisk", "/data/adb/ksu", "/data/adb/ap"};

	private final AtomicBoolean ocupado = new AtomicBoolean(false);

	public DzGuarda(Godot godot) {
		super(godot);
	}

	@NonNull
	@Override
	public String getPluginName() {
		return "DzGuarda";
	}

	@NonNull
	@Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> sinais = new HashSet<>();
		sinais.add(new SignalInfo("examinou", String.class));
		return sinais;
	}

	/** examina numa linha de fundo (não trava o jogo) e responde pelo sinal "examinou" */
	@UsedByGodot
	public void examinar(final String pacotes) {
		if (!ocupado.compareAndSet(false, true)) {
			return;                                    // já examinando: a resposta vem uma vez só
		}
		Thread t = new Thread(() -> {
			String r;
			try {
				r = relatorio(pacotes == null ? "" : pacotes).toString();
			} catch (Throwable e) {
				Log.w(TAG, "relatorio", e);
				r = "{\"erro\":" + JSONObject.quote(String.valueOf(e)) + "}";
			}
			ocupado.set(false);
			emitSignal("examinou", r);
		}, "dz-guarda");
		t.setDaemon(true);
		t.start();
	}

	private Context ctx() {
		Activity a = getActivity();
		return a != null ? a.getApplicationContext() : getContext();
	}

	private JSONObject relatorio(String pacotes) throws Exception {
		JSONObject r = new JSONObject();
		Context c = ctx();
		String pkg = c.getPackageName();
		PackageManager pm = c.getPackageManager();
		ApplicationInfo ai = c.getApplicationInfo();
		r.put("pkg", pkg);
		r.put("sdk", Build.VERSION.SDK_INT);
		// o próprio aplicativo: versão, depurável, quem instalou e com que chave foi assinado
		try {
			PackageInfo pi = pm.getPackageInfo(pkg, 0);
			r.put("vc", Build.VERSION.SDK_INT >= 28 ? pi.getLongVersionCode() : (long) pi.versionCode);
		} catch (Throwable e) {
			r.put("vc", -1);
		}
		r.put("dbg", (ai.flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0);
		r.put("dbgcon", Debug.isDebuggerConnected() || Debug.waitingForDebugger());
		r.put("inst", instalador(pm, pkg));
		r.put("cert", certificados(pm, pkg));
		// onde o jogo está rodando (espaço virtual muda a pasta de dados e o caminho do APK)
		r.put("dir", texto(ai.dataDir));
		r.put("src", texto(ai.sourceDir));
		try {
			r.put("files", c.getFilesDir().getCanonicalPath());
		} catch (Throwable e) {
			r.put("files", "");
		}
		r.put("proc", ler("/proc/self/cmdline", 1).replace('\0', ' ').trim());
		r.put("tracer", tracer());
		JSONArray outros = new JSONArray();
		r.put("maps", mapas(pkg, outros));
		r.put("outros", outros);
		r.put("fios", linhas());
		r.put("xp", xposed());
		// celular: aplicativos procurados, root e emulador
		r.put("apps", instalados(pm, pacotes));
		JSONArray su = new JSONArray();
		for (String s : SU) {
			try {
				if (new File(s).exists()) {
					su.put(s);
				}
			} catch (Throwable ignored) {
			}
		}
		r.put("su", su);
		r.put("tags", texto(Build.TAGS));
		r.put("emu", emulador());
		r.put("modelo", texto(Build.MANUFACTURER) + " " + texto(Build.MODEL));
		return r;
	}

	@SuppressWarnings("deprecation")
	private static String instalador(PackageManager pm, String pkg) {
		try {
			if (Build.VERSION.SDK_INT >= 30) {
				InstallSourceInfo i = pm.getInstallSourceInfo(pkg);
				return texto(i.getInstallingPackageName());
			}
			return texto(pm.getInstallerPackageName(pkg));
		} catch (Throwable e) {
			return "?";
		}
	}

	/** SHA-256 (hex) de cada certificado que assinou o APK, como o apksigner mostra */
	@SuppressWarnings("deprecation")
	private static JSONArray certificados(PackageManager pm, String pkg) {
		JSONArray l = new JSONArray();
		try {
			Signature[] sigs;
			if (Build.VERSION.SDK_INT >= 28) {
				SigningInfo si = pm.getPackageInfo(pkg, PackageManager.GET_SIGNING_CERTIFICATES).signingInfo;
				if (si == null) {
					return l;
				}
				sigs = si.hasMultipleSigners() ? si.getApkContentsSigners() : si.getSigningCertificateHistory();
			} else {
				sigs = pm.getPackageInfo(pkg, PackageManager.GET_SIGNATURES).signatures;
			}
			if (sigs == null) {
				return l;
			}
			MessageDigest md = MessageDigest.getInstance("SHA-256");
			for (Signature s : sigs) {
				byte[] h = md.digest(s.toByteArray());
				StringBuilder sb = new StringBuilder();
				for (byte b : h) {
					sb.append(String.format(Locale.ROOT, "%02x", b & 0xff));
				}
				l.put(sb.toString());
			}
		} catch (Throwable e) {
			Log.w(TAG, "certificados", e);
		}
		return l;
	}

	/** quem está grudado no processo do jogo (depurador, ptrace): 0 = ninguém */
	private static int tracer() {
		try (BufferedReader br = new BufferedReader(new FileReader("/proc/self/status"))) {
			String l;
			while ((l = br.readLine()) != null) {
				if (l.startsWith("TracerPid:")) {
					return Integer.parseInt(l.substring(10).trim());
				}
			}
		} catch (Throwable ignored) {
		}
		return -1;
	}

	/** linhas do mapa de memória do jogo com nomes de ferramenta; e bibliotecas de outros aplicativos (outros) */
	private static JSONArray mapas(String pkg, JSONArray outros) {
		Set<String> achados = new LinkedHashSet<>();
		Set<String> fora = new LinkedHashSet<>();
		try (BufferedReader br = new BufferedReader(new FileReader("/proc/self/maps"))) {
			String l;
			while ((l = br.readLine()) != null) {
				int p = l.indexOf('/');
				if (p < 0) {
					p = l.indexOf('[');
				}
				String cam = p >= 0 ? l.substring(p) : "";
				if (cam.isEmpty()) {
					continue;
				}
				String b = cam.toLowerCase(Locale.ROOT);
				for (String k : NOS_MAPAS) {
					if (b.contains(k)) {
						if (achados.size() < MAX) {
							achados.add(corta(cam));
						}
						break;
					}
				}
				if ((b.startsWith("/data/app/") || b.startsWith("/data/data/") || b.startsWith("/data/user/")
						|| b.startsWith("/mnt/expand/")) && !b.contains(pkg.toLowerCase(Locale.ROOT)) && !permitido(b)) {
					if (fora.size() < MAX) {
						fora.add(corta(cam));
					}
				}
			}
		} catch (Throwable e) {
			achados.add("?erro " + corta(String.valueOf(e)));
		}
		for (String s : fora) {
			outros.put(s);
		}
		JSONArray l = new JSONArray();
		for (String s : achados) {
			l.put(s);
		}
		return l;
	}

	private static boolean permitido(String b) {
		for (String k : DE_FORA_OK) {
			if (b.contains(k)) {
				return true;
			}
		}
		return false;
	}

	/** nomes das linhas de execução do jogo que só ferramentas de injeção usam */
	private static JSONArray linhas() {
		JSONArray l = new JSONArray();
		try {
			File[] fios = new File("/proc/self/task").listFiles();
			if (fios == null) {
				return l;
			}
			Set<String> vistos = new LinkedHashSet<>();
			for (File f : fios) {
				String n = ler(f.getPath() + "/comm", 1).trim();
				String b = n.toLowerCase(Locale.ROOT);
				for (String k : NAS_LINHAS) {
					if (b.contains(k) && vistos.size() < MAX) {
						vistos.add(n);
						break;
					}
				}
			}
			for (String s : vistos) {
				l.put(s);
			}
		} catch (Throwable ignored) {
		}
		return l;
	}

	/** Xposed/LSPosed carregado no processo do jogo */
	private boolean xposed() {
		String[] classes = {"de.robv.android.xposed.XposedBridge", "de.robv.android.xposed.XposedHelpers"};
		ClassLoader[] cls = {ClassLoader.getSystemClassLoader(), DzGuarda.class.getClassLoader()};
		for (String n : classes) {
			for (ClassLoader cl : cls) {
				try {
					if (cl != null) {
						Class.forName(n, false, cl);
						return true;
					}
				} catch (Throwable ignored) {
				}
			}
		}
		for (StackTraceElement e : new Throwable().getStackTrace()) {
			String n = e.getClassName();
			if (n.contains("xposed") || n.contains("Xposed") || n.contains("saurik.substrate")) {
				return true;
			}
		}
		return false;
	}

	/** quais dos pacotes procurados estão instalados (só os do <queries> do manifesto ficam visíveis) */
	@SuppressWarnings("deprecation")
	private static JSONArray instalados(PackageManager pm, String pacotes) {
		JSONArray l = new JSONArray();
		for (String p : pacotes.split(",")) {
			String n = p.trim();
			if (n.isEmpty()) {
				continue;
			}
			try {
				pm.getPackageInfo(n, 0);
				l.put(n);
			} catch (PackageManager.NameNotFoundException ignored) {
			} catch (Throwable ignored) {
			}
		}
		return l;
	}

	/** sinais de emulador (só marca; não bloqueia) */
	private static JSONArray emulador() {
		JSONArray l = new JSONArray();
		String fp = texto(Build.FINGERPRINT).toLowerCase(Locale.ROOT);
		String mo = texto(Build.MODEL).toLowerCase(Locale.ROOT);
		String fa = texto(Build.MANUFACTURER).toLowerCase(Locale.ROOT);
		String hw = texto(Build.HARDWARE).toLowerCase(Locale.ROOT);
		String pr = texto(Build.PRODUCT).toLowerCase(Locale.ROOT);
		String br = texto(Build.BRAND).toLowerCase(Locale.ROOT);
		String dv = texto(Build.DEVICE).toLowerCase(Locale.ROOT);
		if (fp.startsWith("generic") || fp.startsWith("unknown") || fp.contains("/sdk_gphone") || fp.contains("vbox")) {
			l.put("fingerprint");
		}
		if (mo.contains("google_sdk") || mo.contains("emulator") || mo.contains("android sdk built for") || mo.contains("sdk_gphone")) {
			l.put("modelo");
		}
		if (fa.contains("genymotion") || fa.contains("bluestacks") || fa.contains("netease") || fa.contains("microvirt")) {
			l.put("fabricante");
		}
		if (hw.equals("goldfish") || hw.equals("ranchu") || hw.contains("vbox86") || hw.contains("nox") || hw.contains("ttvm")) {
			l.put("hardware");
		}
		if (pr.contains("sdk") || pr.contains("vbox86p") || pr.contains("emulator") || pr.contains("simulator") || pr.contains("nox")) {
			l.put("produto");
		}
		if (br.startsWith("generic") && dv.startsWith("generic")) {
			l.put("marca");
		}
		String qemu = prop("ro.kernel.qemu");
		if ("1".equals(qemu) || "1".equals(prop("ro.boot.qemu"))) {
			l.put("qemu");
		}
		String[] arquivos = {"/dev/socket/qemud", "/dev/qemu_pipe", "/system/lib/libc_malloc_debug_qemu.so",
				"/sys/qemu_trace", "/system/bin/qemu-props", "/dev/socket/genyd", "/dev/socket/baseband_genyd",
				"/system/bin/nox-prop", "/system/bin/ldinit", "/system/bin/microvirt-prop", "/data/.bluestacks.prop"};
		for (String a : arquivos) {
			try {
				if (new File(a).exists()) {
					l.put(a);
				}
			} catch (Throwable ignored) {
			}
		}
		return l;
	}

	private static String prop(String k) {
		try {
			Class<?> sp = Class.forName("android.os.SystemProperties");
			Method g = sp.getMethod("get", String.class);
			return texto((String) g.invoke(null, k));
		} catch (Throwable e) {
			return "";
		}
	}

	private static String ler(String caminho, int linhas) {
		StringBuilder sb = new StringBuilder();
		try (BufferedReader br = new BufferedReader(new FileReader(caminho))) {
			String l;
			int n = 0;
			while (n < linhas && (l = br.readLine()) != null) {
				sb.append(l);
				n++;
			}
		} catch (Throwable ignored) {
		}
		return sb.toString();
	}

	private static String corta(String s) {
		return s.length() > MAX_LINHA ? s.substring(0, MAX_LINHA) : s;
	}

	private static String texto(CharSequence s) {
		return s == null ? "" : s.toString();
	}
}
