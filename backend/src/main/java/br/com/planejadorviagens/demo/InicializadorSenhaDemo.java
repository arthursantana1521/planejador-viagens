package br.com.planejadorviagens.demo;

import java.util.List;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import br.com.planejadorviagens.usuario.Usuario;
import br.com.planejadorviagens.usuario.UsuarioRepositorio;

/**
 * Login de demonstração (D30): ao subir a API, se DEMO_SENHA estiver definida,
 * os usuários da carga de exemplo (e-mails do domínio de demo) recebem essa senha.
 * Nem a senha nem o hash ficam no repositório.
 */
@Component
public class InicializadorSenhaDemo implements ApplicationRunner {

    private static final Logger LOG = LoggerFactory.getLogger(InicializadorSenhaDemo.class);
    private static final int TAMANHO_MINIMO_SENHA = 8;

    private final PropriedadesDemo propriedades;
    private final UsuarioRepositorio usuarioRepositorio;
    private final PasswordEncoder codificadorDeSenha;

    public InicializadorSenhaDemo(PropriedadesDemo propriedades, UsuarioRepositorio usuarioRepositorio,
            PasswordEncoder codificadorDeSenha) {
        this.propriedades = propriedades;
        this.usuarioRepositorio = usuarioRepositorio;
        this.codificadorDeSenha = codificadorDeSenha;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments argumentos) {
        String senha = propriedades.senha();
        if (!StringUtils.hasText(senha)) {
            LOG.info("Login de demonstração desligado (DEMO_SENHA vazia).");
            return;
        }
        if (senha.length() < TAMANHO_MINIMO_SENHA) {
            throw new IllegalStateException("DEMO_SENHA precisa ter pelo menos " + TAMANHO_MINIMO_SENHA + " caracteres.");
        }
        if (!StringUtils.hasText(propriedades.dominioEmail())) {
            throw new IllegalStateException("demo.dominio-email não pode ficar vazio.");
        }

        List<Usuario> usuarios = usuarioRepositorio.findByEmailEndingWith("@" + propriedades.dominioEmail());
        String hash = codificadorDeSenha.encode(senha);
        usuarios.forEach(usuario -> usuario.definirSenhaHash(hash));

        // Nunca registrar a senha no log: só quantos usuários foram atualizados.
        LOG.info("Senha de demonstração definida para {} usuário(s) @{}.", usuarios.size(),
                propriedades.dominioEmail());
    }
}
