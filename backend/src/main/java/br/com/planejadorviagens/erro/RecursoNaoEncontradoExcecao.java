package br.com.planejadorviagens.erro;

import org.springframework.http.HttpStatus;

public class RecursoNaoEncontradoExcecao extends ExcecaoDeNegocio {

    public RecursoNaoEncontradoExcecao(String mensagem) {
        super(mensagem);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.NOT_FOUND;
    }
}
