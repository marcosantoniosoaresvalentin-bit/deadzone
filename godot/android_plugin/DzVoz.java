package com.deadzone.voz;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.media.audiofx.AcousticEchoCanceler;
import android.media.audiofx.AudioEffect;
import android.media.audiofx.AutomaticGainControl;
import android.media.audiofx.NoiseSuppressor;
import android.os.Process;
import android.os.SystemClock;
import android.util.Log;

import androidx.annotation.NonNull;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONObject;

/**
 * Microfone da voz pelo caminho de chamada do próprio Android: fonte VOICE_COMMUNICATION (o aparelho tira o eco do
 * alto-falante e o chiado do ambiente) mais os efeitos de cancelamento de eco, supressão de ruído e ganho automático,
 * quando o aparelho tem. O microfone do Godot (OpenSL com um buffer só e sem preset de gravação) estala e chia no
 * celular; aqui uma linha de fundo lê blocos de 20 ms e guarda até 2 s num anel, e o jogo só busca as amostras.
 * Não muda o modo de áudio do aparelho (o modo de ligação mandaria o som do jogo para o alto-falante de ouvido).
 *
 * No GDScript: Engine.get_singleton("DzVoz")   (a permissão RECORD_AUDIO o jogo pede antes, como já faz)
 *   abrir(taxa)  -> true se abriu (taxa em Hz, 8000 a 48000; já aberto na mesma taxa: true sem reabrir)
 *   ler(max)     -> até max amostras, as mais velhas primeiro (PackedFloat32Array mono, -1..1; vazio: nada novo)
 *   aberto()     -> false se a captura parou sozinha (app em segundo plano, erro do gravador): chamar abrir de novo
 *   fechar()     -> solta o microfone (pode chamar sempre)
 *   info()       -> JSON {aberto, taxa, fonte "voz"|"mic", aec, ns, agc, perdidas, erro} para diagnóstico
 */
public class DzVoz extends GodotPlugin {
	private static final String TAG = "DzVoz";
	private static final float[] VAZIO = new float[0];

	private volatile Captura atual;          // null: microfone fechado
	private volatile String erro = "";       // por que o último abrir() falhou

	public DzVoz(Godot godot) {
		super(godot);
	}

	@NonNull
	@Override
	public String getPluginName() {
		return "DzVoz";
	}

	@UsedByGodot
	public synchronized boolean abrir(int taxa) {
		Captura c = null;
		try {
			Captura velha = atual;
			if (velha != null && velha.vivo && velha.taxa == taxa) {
				return true;
			}
			fechar();                                    // parada, ou aberta em outra taxa
			if (taxa < 8000 || taxa > 48000) {
				return falhou("taxa inválida: " + taxa);
			}
			Activity a = getActivity();
			if (a == null) {
				return falhou("sem tela");
			}
			if (a.checkCallingOrSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
				return falhou("sem permissão do microfone");
			}
			int min = AudioRecord.getMinBufferSize(taxa, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
			int buf = Math.max(min * 2, taxa * 2 / 5);   // pelo menos 200 ms de folga dentro do gravador
			buf += buf & 1;                              // bytes inteiros de amostras de 16 bits
			String fonte = "voz";
			AudioRecord rec = gravador(MediaRecorder.AudioSource.VOICE_COMMUNICATION, taxa, buf);
			if (rec == null) {
				fonte = "mic";                           // aparelho sem a fonte de chamada: microfone comum
				rec = gravador(MediaRecorder.AudioSource.MIC, taxa, buf);
			}
			if (rec == null) {
				return falhou("o gravador não abriu (taxa " + taxa + ", mínimo " + min + ")");
			}
			c = new Captura(rec, taxa, fonte);
			int sessao = rec.getAudioSessionId();
			c.aec = efeito("aec", sessao);
			c.ns = efeito("ns", sessao);
			c.agc = efeito("agc", sessao);
			rec.startRecording();
			if (rec.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) {
				c.fechar();
				return falhou("o gravador não começou (microfone ocupado?)");
			}
			Thread t = new Thread(c, "dz-voz");
			t.setDaemon(true);
			c.fio = t;
			t.start();
			atual = c;
			erro = "";
			Log.i(TAG, "aberto: " + taxa + " Hz, fonte " + fonte + ", buffer " + buf + " (mínimo " + min + "), aec "
					+ (c.aec != null) + ", ns " + (c.ns != null) + ", agc " + (c.agc != null));
			return true;
		} catch (Throwable e) {
			Log.w(TAG, "abrir", e);
			if (c != null && c != atual) {
				c.fechar();
			}
			return falhou(String.valueOf(e));
		}
	}

	/** até max amostras guardadas, as mais velhas primeiro (vazio se não tem nada) */
	@UsedByGodot
	public float[] ler(int max) {
		try {
			Captura c = atual;
			if (c != null && max > 0) {
				return c.ler(max);
			}
		} catch (Throwable e) {
			Log.w(TAG, "ler", e);
		}
		return VAZIO;
	}

	@UsedByGodot
	public boolean aberto() {
		try {
			Captura c = atual;
			return c != null && c.vivo;
		} catch (Throwable e) {
			return false;
		}
	}

	@UsedByGodot
	public synchronized void fechar() {
		try {
			Captura c = atual;
			atual = null;
			if (c != null) {
				c.fechar();
				Log.i(TAG, "fechado (amostras perdidas: " + c.perdidas() + ")");
			}
		} catch (Throwable e) {
			Log.w(TAG, "fechar", e);
		}
	}

	@UsedByGodot
	public String info() {
		try {
			Captura c = atual;
			JSONObject j = new JSONObject();
			j.put("aberto", c != null && c.vivo);
			j.put("taxa", c != null ? c.taxa : 0);
			j.put("fonte", c != null ? c.fonte : "");
			j.put("aec", c != null && c.aec != null);
			j.put("ns", c != null && c.ns != null);
			j.put("agc", c != null && c.agc != null);
			j.put("perdidas", c != null ? c.perdidas() : 0L);
			j.put("erro", erro);
			return j.toString();
		} catch (Throwable e) {
			return "{\"aberto\":false}";
		}
	}

	/** app saindo da frente: solta o microfone (o jogo também fecha na pausa e abre de novo na volta) */
	@Override
	public void onMainPause() {
		fechar();
	}

	@Override
	public void onMainDestroy() {
		fechar();
	}

	private boolean falhou(String porque) {
		erro = porque;
		Log.w(TAG, "abrir: " + porque);
		return false;
	}

	/** gravador pronto para começar; null se a fonte não abre neste aparelho (a permissão é conferida em abrir) */
	@SuppressLint("MissingPermission")
	private static AudioRecord gravador(int fonte, int taxa, int buf) {
		AudioRecord r = null;
		try {
			r = new AudioRecord(fonte, taxa, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, buf);
			if (r.getState() == AudioRecord.STATE_INITIALIZED) {
				return r;
			}
			Log.w(TAG, "o gravador da fonte " + fonte + " não iniciou");
		} catch (Throwable e) {
			Log.w(TAG, "gravador da fonte " + fonte, e);
		}
		if (r != null) {
			try {
				r.release();
			} catch (Throwable ignored) {
			}
		}
		return null;
	}

	/** liga no gravador um efeito do aparelho ("aec", "ns" ou "agc"); null se o aparelho não tem ou não ligou */
	private static AudioEffect efeito(String qual, int sessao) {
		AudioEffect e = null;
		try {
			if ("aec".equals(qual)) {
				e = AcousticEchoCanceler.isAvailable() ? AcousticEchoCanceler.create(sessao) : null;
			} else if ("ns".equals(qual)) {
				e = NoiseSuppressor.isAvailable() ? NoiseSuppressor.create(sessao) : null;
			} else {
				e = AutomaticGainControl.isAvailable() ? AutomaticGainControl.create(sessao) : null;
			}
			if (e != null) {
				e.setEnabled(true);
				if (e.getEnabled()) {
					return e;
				}
			}
		} catch (Throwable t) {
			Log.w(TAG, "efeito " + qual, t);
		}
		soltar(e);
		return null;
	}

	private static void soltar(AudioEffect e) {
		if (e != null) {
			try {
				e.release();
			} catch (Throwable ignored) {
			}
		}
	}

	/** uma abertura do microfone: o gravador, os efeitos e a linha de fundo que enche o anel de 2 s */
	private static final class Captura implements Runnable {
		final AudioRecord rec;
		final int taxa;
		final String fonte;
		final float[] anel;                      // amostras que o jogo ainda não leu (circular)
		final Object trava = new Object();
		AudioEffect aec, ns, agc;
		Thread fio;
		volatile boolean vivo = true;
		int ini, qtd;                            // a mais velha e quantas tem (sob a trava)
		long perdidas;                           // jogadas fora porque o jogo não leu a tempo

		Captura(AudioRecord rec, int taxa, String fonte) {
			this.rec = rec;
			this.taxa = taxa;
			this.fonte = fonte;
			anel = new float[taxa * 2];
		}

		@Override
		public void run() {
			try {
				Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_AUDIO);
			} catch (Throwable ignored) {
			}
			short[] pcm = new short[taxa / 50];          // 20 ms
			try {
				while (vivo) {
					int n = rec.read(pcm, 0, pcm.length);   // espera o bloco encher
					if (n < 0) {
						Log.w(TAG, "o gravador parou: " + n);
						break;
					}
					if (n == 0) {
						SystemClock.sleep(5);
						continue;
					}
					guardar(pcm, n);
				}
			} catch (Throwable e) {
				Log.w(TAG, "leitura", e);
			}
			vivo = false;
		}

		private void guardar(short[] pcm, int n) {
			synchronized (trava) {
				int cap = anel.length;
				for (int i = 0; i < n; i++) {
					int p = ini + qtd;
					anel[p < cap ? p : p - cap] = pcm[i] / 32768f;
					if (qtd < cap) {
						qtd++;
					} else {                             // cheio: a mais velha some
						ini = ini + 1 < cap ? ini + 1 : 0;
						perdidas++;
					}
				}
			}
		}

		float[] ler(int max) {
			synchronized (trava) {
				int n = Math.min(max, qtd);
				if (n <= 0) {
					return VAZIO;
				}
				float[] r = new float[n];
				int a = Math.min(n, anel.length - ini);
				System.arraycopy(anel, ini, r, 0, a);
				System.arraycopy(anel, 0, r, a, n - a);
				ini = (ini + n) % anel.length;
				qtd -= n;
				return r;
			}
		}

		long perdidas() {
			synchronized (trava) {
				return perdidas;
			}
		}

		/** para a linha de fundo (espera até 300 ms), solta os efeitos e o gravador e esvazia o anel */
		void fechar() {
			vivo = false;
			Thread t = fio;
			if (t != null && t != Thread.currentThread()) {
				try {
					t.join(300);
				} catch (InterruptedException e) {
					Thread.currentThread().interrupt();
				}
			}
			try {
				rec.stop();                              // também destrava uma leitura que ficou presa
			} catch (Throwable ignored) {
			}
			soltar(aec);
			soltar(ns);
			soltar(agc);
			try {
				rec.release();
			} catch (Throwable ignored) {
			}
			synchronized (trava) {
				ini = 0;
				qtd = 0;
			}
		}
	}
}
