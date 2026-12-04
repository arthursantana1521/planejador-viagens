package br.com.planejadorviagens.autenticacao;

import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.Optional;

import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import br.com.planejadorviagens.erro.RequisicaoInvalidaExcecao;
import br.com.planejadorviagens.usuario.Usuario;
import br.com.planejadorviagens.usuario.UsuarioRepositorio;
import br.com.planejadorviagens.usuario.UsuarioResposta;

@Service
public class AutenticacaoServico {

    /** BCrypt ignora o que passa de 72 bytes: senhas maiores são recusadas. */
    private static final int LIMITE_BYTES_SENHA = 72;
    private static final String TIPO_TOKEN = "Bearer";

    private final UsuarioRepositorio usuarioRepositorio;
    private final PasswordEncoder codificadorDeSenha;
    private final TokenServico tokenServico;

    /**
     * Hash usado quando o e-mail não existe: a conferência de senha roda do mesmo
     * jeito, então a resposta demora o mesmo tempo e não revela se a conta existe.
     */
    private final String hashFicticio;

    public AutenticacaoServico(UsuarioRepositorio usuarioRepositorio, PasswordEncoder codificadorDeSenha,
            TokenServico tokenServico) {
        this.usuarioRepositorio = usuarioRepositorio;
        this.codificadorDeSenha = codificadorDeSenha;
        this.tokenServico = tokenServico;
        this.hashFicticio = codificadorDeSenha.encode("valor-qualquer-so-para-igualar-o-tempo");
    }

    @Transactional
    public TokenResposta cadastrar(CadastroRequisicao requisicao) {
        String email = normalizarEmail(requisicao.email());
        validarTamanhoEmBytes(requisicao.senha());

        if (usuarioRepositorio.existsByEmail(email)) {
            throw new EmailJaCadastradoExcecao();
        }

        Usuario usuario = Usuario.comSenha(requisicao.nome().trim(), email,
                codificadorDeSenha.encode(requisicao.senha()));
        try {
            usuario = usuarioRepositorio.saveAndFlush(usuario);
        } catch (DataIntegrityViolationException excecao) {
            // Dois cadastros simultâneos com o mesmo e-mail: o UNIQUE do banco barra o segundo.
            if (violouConstraint(excecao, "UK_USUARIO_EMAIL")) {
                throw new EmailJaCadastradoExcecao();
            }
            throw excecao;
        }
        return gerarResposta(usuario);
    }

    @Transactional(readOnly = true)
    public TokenResposta entrar(LoginRequisicao requisicao) {
        if (requisicao.senha().getBytes(StandardCharsets.UTF_8).length > LIMITE_BYTES_SENHA) {
            throw new CredenciaisInvalidasExcecao();
        }

        Optional<Usuario> usuario = usuarioRepositorio.findByEmail(normalizarEmail(requisicao.email()));

        // Usuário só com Google (sem senha) também cai no hash fictício e é recusado.
        String hash = usuario.filter(Usuario::temSenha).map(Usuario::getSenhaHash).orElse(hashFicticio);
        boolean senhaConfere = codificadorDeSenha.matches(requisicao.senha(), hash);

        if (usuario.isEmpty() || !usuario.get().temSenha() || !senhaConfere) {
            throw new CredenciaisInvalidasExcecao();
        }
        return gerarResposta(usuario.get());
    }

    static String normalizarEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private static void validarTamanhoEmBytes(String senha) {
        if (senha.getBytes(StandardCharsets.UTF_8).length > LIMITE_BYTES_SENHA) {
            throw new RequisicaoInvalidaExcecao(
                    "A senha é longa demais (máximo de 72 bytes; letras acentuadas contam como 2).");
        }
    }

    private static boolean violouConstraint(DataIntegrityViolationException excecao, String constraint) {
        for (Throwable causa = excecao; causa != null; causa = causa.getCause()) {
            if (causa.getMessage() != null && causa.getMessage().toUpperCase(Locale.ROOT).contains(constraint)) {
                return true;
            }
        }
        return false;
    }

    private TokenResposta gerarResposta(Usuario usuario) {
        TokenServico.TokenGerado token = tokenServico.gerar(usuario);
        return new TokenResposta(token.valor(), TIPO_TOKEN, token.expiraEm(), UsuarioResposta.de(usuario));
    }
}
