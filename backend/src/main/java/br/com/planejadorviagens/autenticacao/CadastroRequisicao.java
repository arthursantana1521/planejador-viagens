package br.com.planejadorviagens.autenticacao;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/**
 * Dados do cadastro. As regras do e-mail espelham as constraints do banco
 * (CK_USUARIO_EMAIL_FORMATO), para o erro chegar como 400 com mensagem clara.
 */
public record CadastroRequisicao(

        @NotBlank(message = "Informe o nome.")
        @Size(max = 100, message = "O nome pode ter no máximo 100 caracteres.")
        String nome,

        @NotBlank(message = "Informe o e-mail.")
        @Size(max = 254, message = "O e-mail pode ter no máximo 254 caracteres.")
        @Pattern(regexp = "^\\s*[^@\\s]+@[^@\\s]+\\.[^@\\s]+\\s*$", message = "E-mail inválido.")
        String email,

        // BCrypt só considera os primeiros 72 bytes; o service confere em bytes (acentos ocupam 2).
        @NotBlank(message = "Informe a senha.")
        @Size(min = 8, max = 72, message = "A senha deve ter entre 8 e 72 caracteres.")
        String senha) {

    /** Nunca mostrar a senha em logs ou mensagens. */
    @Override
    public String toString() {
        return "CadastroRequisicao[nome=" + nome + ", email=" + email + ", senha=***]";
    }
}
