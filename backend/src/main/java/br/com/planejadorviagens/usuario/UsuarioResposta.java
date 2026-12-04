package br.com.planejadorviagens.usuario;

/** Dados públicos do usuário: nunca inclui hash de senha nem Google ID. */
public record UsuarioResposta(Long id, String nome, String email) {

    public static UsuarioResposta de(Usuario usuario) {
        return new UsuarioResposta(usuario.getId(), usuario.getNome(), usuario.getEmail());
    }
}
