package br.com.planejadorviagens.erro;

import org.springframework.http.HttpStatus;

/**
 * Base dos erros esperados da aplicação. Cada subclasse define o status HTTP;
 * o TratadorErros transforma em resposta padrão (ProblemDetail).
 * A mensagem vai para o cliente: nunca colocar detalhe interno nela.
 */
public abstract class ExcecaoDeNegocio extends RuntimeException {

    protected ExcecaoDeNegocio(String mensagem) {
        super(mensagem);
    }

    public abstract HttpStatus status();
}
