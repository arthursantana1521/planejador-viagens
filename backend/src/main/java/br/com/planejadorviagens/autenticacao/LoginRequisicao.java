package br.com.planejadorviagens.autenticacao;

import jakarta.validation.constraints.NotBlank;

public record LoginRequisicao(

        @NotBlank(message = "Informe o e-mail.")
        String email,

        @NotBlank(message = "Informe a senha.")
        String senha) {

    /** Nunca mostrar a senha em logs ou mensagens. */
    @Override
    public String toString() {
        return "LoginRequisicao[email=" + email + ", senha=***]";
    }
}
