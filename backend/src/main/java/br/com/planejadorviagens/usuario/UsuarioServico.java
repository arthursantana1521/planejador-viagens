package br.com.planejadorviagens.usuario;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import br.com.planejadorviagens.erro.RecursoNaoEncontradoExcecao;

@Service
public class UsuarioServico {

    private final UsuarioRepositorio usuarioRepositorio;

    public UsuarioServico(UsuarioRepositorio usuarioRepositorio) {
        this.usuarioRepositorio = usuarioRepositorio;
    }

    @Transactional(readOnly = true)
    public UsuarioResposta buscarPorId(Long id) {
        return usuarioRepositorio.findById(id)
                .map(UsuarioResposta::de)
                .orElseThrow(() -> new RecursoNaoEncontradoExcecao("Usuário não encontrado."));
    }
}
