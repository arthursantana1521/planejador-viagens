package br.com.planejadorviagens.erro;

import org.springframework.http.HttpStatus;

public class RequisicaoInvalidaExcecao extends ExcecaoDeNegocio {

    public RequisicaoInvalidaExcecao(String mensagem) {
        super(mensagem);
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.BAD_REQUEST;
    }
}
