package br.com.planejadorviagens.autenticacao;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import jakarta.validation.Valid;

/** Rotas públicas de cadastro e login (liberadas na ConfiguracaoSeguranca). */
@RestController
@RequestMapping("/api/autenticacao")
public class AutenticacaoControlador {

    private final AutenticacaoServico autenticacaoServico;

    public AutenticacaoControlador(AutenticacaoServico autenticacaoServico) {
        this.autenticacaoServico = autenticacaoServico;
    }

    /** Cria a conta e já devolve o token (o usuário entra direto). */
    @PostMapping("/cadastro")
    @ResponseStatus(HttpStatus.CREATED)
    public TokenResposta cadastrar(@Valid @RequestBody CadastroRequisicao requisicao) {
        return autenticacaoServico.cadastrar(requisicao);
    }

    @PostMapping("/login")
    public TokenResposta entrar(@Valid @RequestBody LoginRequisicao requisicao) {
        return autenticacaoServico.entrar(requisicao);
    }
}
