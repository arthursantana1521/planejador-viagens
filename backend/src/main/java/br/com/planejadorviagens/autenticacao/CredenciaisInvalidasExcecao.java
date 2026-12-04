package br.com.planejadorviagens.autenticacao;

import org.springframework.http.HttpStatus;

import br.com.planejadorviagens.erro.ExcecaoDeNegocio;

/**
 * Login recusado. A mensagem é a mesma para e-mail inexistente e senha errada,
 * para não revelar quais e-mails têm conta.
 */
public class CredenciaisInvalidasExcecao extends ExcecaoDeNegocio {

    public CredenciaisInvalidasExcecao() {
        super("E-mail ou senha inválidos.");
    }

    @Override
    public HttpStatus status() {
        return HttpStatus.UNAUTHORIZED;
    }
}
