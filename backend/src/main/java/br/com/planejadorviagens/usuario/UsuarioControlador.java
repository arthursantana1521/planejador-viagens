package br.com.planejadorviagens.usuario;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/usuarios")
public class UsuarioControlador {

    private final UsuarioServico usuarioServico;

    public UsuarioControlador(UsuarioServico usuarioServico) {
        this.usuarioServico = usuarioServico;
    }

    /** Usuário dono do token. O "sub" do JWT é o ID do usuário. */
    @GetMapping("/atual")
    public UsuarioResposta atual(@AuthenticationPrincipal Jwt token) {
        return usuarioServico.buscarPorId(Long.valueOf(token.getSubject()));
    }
}
