package com.deadzone.google;

import android.app.Activity;
import android.os.CancellationSignal;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.credentials.ClearCredentialStateRequest;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.ClearCredentialException;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.Executor;

/**
 * Login com a conta Google direto no jogo: abre a janela de contas do Android (sem navegador)
 * e devolve ao jogo o token do Google, que o jogo troca por uma conta do Firebase.
 *
 * No GDScript: Engine.get_singleton("DzGoogle")
 *   entrar(client_id_web)  -> sinal "entrou"(token, nome, email) ou "falhou"(tipo, detalhe)
 *   sair()                 -> esquece a conta escolhida (na próxima vez a janela pergunta de novo)
 * tipo do "falhou": "cancelou" (a pessoa fechou a janela), "sem_conta" (nenhuma conta Google no
 * aparelho) ou "erro" (qualquer outro problema; o jogo usa o navegador como reserva).
 */
public class DzGoogle extends GodotPlugin {
	private static final String TAG = "DzGoogle";
	private final Executor direto = Runnable::run;

	public DzGoogle(Godot godot) {
		super(godot);
	}

	@NonNull
	@Override
	public String getPluginName() {
		return "DzGoogle";
	}

	@NonNull
	@Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> sinais = new HashSet<>();
		sinais.add(new SignalInfo("entrou", String.class, String.class, String.class));
		sinais.add(new SignalInfo("falhou", String.class, String.class));
		return sinais;
	}

	@UsedByGodot
	public void entrar(final String clientId) {
		final Activity tela = getActivity();
		if (tela == null) {
			emitSignal("falhou", "erro", "sem tela");
			return;
		}
		runOnHostThread(() -> pedir(tela, clientId));
	}

	private void pedir(Activity tela, String clientId) {
		try {
			GetSignInWithGoogleOption opcao = new GetSignInWithGoogleOption.Builder(clientId).build();
			GetCredentialRequest pedido = new GetCredentialRequest.Builder().addCredentialOption(opcao).build();
			CredentialManager.create(tela).getCredentialAsync(tela, pedido, new CancellationSignal(), direto,
					new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
						@Override
						public void onResult(GetCredentialResponse resposta) {
							recebeu(resposta.getCredential());
						}

						@Override
						public void onError(@NonNull GetCredentialException e) {
							String tipo = "erro";
							if (e instanceof GetCredentialCancellationException) {
								tipo = "cancelou";
							} else if (e instanceof NoCredentialException) {
								tipo = "sem_conta";
							}
							Log.w(TAG, "falhou: " + e.getType() + " " + e.getMessage());
							emitSignal("falhou", tipo, texto(e.getType()) + " " + texto(e.getMessage()));
						}
					});
		} catch (Throwable t) {
			Log.w(TAG, "erro ao abrir a janela de contas", t);
			emitSignal("falhou", "erro", texto(t.toString()));
		}
	}

	private void recebeu(Credential credencial) {
		try {
			if (credencial instanceof CustomCredential
					&& GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(credencial.getType())) {
				GoogleIdTokenCredential google = GoogleIdTokenCredential.createFrom(credencial.getData());
				emitSignal("entrou", texto(google.getIdToken()), texto(google.getDisplayName()), texto(google.getId()));
			} else {
				emitSignal("falhou", "erro", "credencial inesperada: " + texto(credencial.getType()));
			}
		} catch (Throwable t) {
			Log.w(TAG, "erro ao ler a conta", t);
			emitSignal("falhou", "erro", texto(t.toString()));
		}
	}

	@UsedByGodot
	public void sair() {
		final Activity tela = getActivity();
		if (tela == null) {
			return;
		}
		runOnHostThread(() -> {
			try {
				CredentialManager.create(tela).clearCredentialStateAsync(new ClearCredentialStateRequest(),
						new CancellationSignal(), direto,
						new CredentialManagerCallback<Void, ClearCredentialException>() {
							@Override
							public void onResult(Void nada) {
							}

							@Override
							public void onError(@NonNull ClearCredentialException e) {
								Log.w(TAG, "sair: " + e.getMessage());
							}
						});
			} catch (Throwable t) {
				Log.w(TAG, "sair", t);
			}
		});
	}

	private static String texto(CharSequence s) {
		return s == null ? "" : s.toString();
	}
}
