package br.com.planejadorviagens.autenticacao;

import java.time.Instant;

import br.com.planejadorviagens.usuario.UsuarioResposta;

/** Resposta de cadastro e login. O front envia o token em "Authorization: Bearer <token>". */
public record TokenResposta(String token, String tipo, Instant expiraEm, UsuarioResposta usuario) {
}
