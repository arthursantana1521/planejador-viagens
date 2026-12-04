package br.com.planejadorviagens.autenticacao;

import org.springframework.http.HttpStatus;

import br.com.planejadorviagens.erro.ExcecaoDeNegocio;

public class EmailJaCadastradoExcecao extends ExcecaoDeNegocio {

    public EmailJaCadastradoExcecao() {
        super("Já existe uma conta com este e-mail.");
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.CONFLICT;
    }
}
