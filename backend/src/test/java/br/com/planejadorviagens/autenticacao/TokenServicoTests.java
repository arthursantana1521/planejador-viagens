package br.com.planejadorviagens.autenticacao;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;

import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;

import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;
import org.springframework.test.util.ReflectionTestUtils;

import com.nimbusds.jose.jwk.source.ImmutableSecret;

import br.com.planejadorviagens.seguranca.PropriedadesJwt;
import br.com.planejadorviagens.usuario.Usuario;

/** Teste unitário do token: gera com o TokenServico e valida como a API valida. */
class TokenServicoTests {

    private static final String EMISSOR = "planejador-viagens";
    private static final SecretKey CHAVE = chave("chave-de-teste-com-mais-de-32-caracteres-aqui");

    private final PropriedadesJwt propriedades =
            new PropriedadesJwt("chave-de-teste-com-mais-de-32-caracteres-aqui", Duration.ofHours(2), EMISSOR);

    private static SecretKey chave(String texto) {
        return new SecretKeySpec(texto.getBytes(StandardCharsets.UTF_8), "HmacSHA256");
    }

    /** Mesmo decodificador da ConfiguracaoSeguranca: assinatura + validade + emissor. */
    private static JwtDecoder decodificador(SecretKey chave, String emissor) {
        NimbusJwtDecoder decodificador = NimbusJwtDecoder.withSecretKey(chave).macAlgorithm(MacAlgorithm.HS256).build();
        decodificador.setJwtValidator(JwtValidators.createDefaultWithIssuer(emissor));
        return decodificador;
    }

    private TokenServico servico(SecretKey chave, PropriedadesJwt propriedades, Instant agora) {
        return new TokenServico(new NimbusJwtEncoder(new ImmutableSecret<>(chave)), propriedades,
                Clock.fixed(agora, ZoneOffset.UTC));
    }

    private static Usuario usuarioComId(long id) {
        Usuario usuario = Usuario.comSenha("Ana", "ana@teste.com", "hash");
        ReflectionTestUtils.setField(usuario, "id", id);
        return usuario;
    }

    @Test
    void tokenTemIdEmailEmissorEValidadeDeDuasHoras() {
        Instant agora = Instant.now().truncatedTo(ChronoUnit.SECONDS);

        TokenServico.TokenGerado gerado = servico(CHAVE, propriedades, agora).gerar(usuarioComId(42));
        Jwt token = decodificador(CHAVE, EMISSOR).decode(gerado.valor());

        assertThat(token.getSubject()).isEqualTo("42");
        assertThat(token.getClaimAsString("email")).isEqualTo("ana@teste.com");
        // getIssuer() tentaria converter para URL; o emissor aqui é um nome simples.
        assertThat(token.getClaimAsString("iss")).isEqualTo(EMISSOR);
        assertThat(token.getExpiresAt()).isEqualTo(agora.plus(Duration.ofHours(2)));
        assertThat(gerado.expiraEm()).isEqualTo(token.getExpiresAt());
    }

    @Test
    void tokenExpiradoERecusado() {
        Instant tresHorasAtras = Instant.now().minus(Duration.ofHours(3));

        String token = servico(CHAVE, propriedades, tresHorasAtras).gerar(usuarioComId(42)).valor();

        assertThatThrownBy(() -> decodificador(CHAVE, EMISSOR).decode(token)).isInstanceOf(JwtException.class);
    }

    @Test
    void tokenAssinadoComOutraChaveERecusado() {
        SecretKey outraChave = chave("outra-chave-qualquer-com-mais-de-32-caracteres");

        String token = servico(outraChave, propriedades, Instant.now()).gerar(usuarioComId(42)).valor();

        assertThatThrownBy(() -> decodificador(CHAVE, EMISSOR).decode(token)).isInstanceOf(JwtException.class);
    }

    @Test
    void tokenDeOutroEmissorERecusado() {
        PropriedadesJwt outroSistema = new PropriedadesJwt(
                "chave-de-teste-com-mais-de-32-caracteres-aqui", Duration.ofHours(2), "outro-sistema");

        String token = servico(CHAVE, outroSistema, Instant.now()).gerar(usuarioComId(42)).valor();

        assertThatThrownBy(() -> decodificador(CHAVE, EMISSOR).decode(token)).isInstanceOf(JwtException.class);
    }

    @Test
    void segredoCurtoImpedeAApiDeSubir() {
        assertThatThrownBy(() -> new PropriedadesJwt("curto", Duration.ofHours(2), EMISSOR))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("JWT_SEGREDO");
    }
}
