package br.com.planejadorviagens.autenticacao;

import java.time.Clock;
import java.time.Instant;

import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.stereotype.Service;

import br.com.planejadorviagens.seguranca.PropriedadesJwt;
import br.com.planejadorviagens.usuario.Usuario;

/** Gera o token de acesso (JWT assinado com HMAC-SHA256). */
@Service
public class TokenServico {

    private final JwtEncoder codificadorJwt;
    private final PropriedadesJwt propriedades;
    private final Clock relogio;

    public TokenServico(JwtEncoder codificadorJwt, PropriedadesJwt propriedades, Clock relogio) {
        this.codificadorJwt = codificadorJwt;
        this.propriedades = propriedades;
        this.relogio = relogio;
    }

    public TokenGerado gerar(Usuario usuario) {
        Instant agora = relogio.instant();
        Instant expiraEm = agora.plus(propriedades.validade());

        // Só o necessário: quem é (sub = ID) e o e-mail. Papéis NÃO vão no token (D35).
        JwtClaimsSet dados = JwtClaimsSet.builder()
                .issuer(propriedades.emissor())
                .issuedAt(agora)
                .expiresAt(expiraEm)
                .subject(String.valueOf(usuario.getId()))
                .claim("email", usuario.getEmail())
                .build();

        JwsHeader cabecalho = JwsHeader.with(MacAlgorithm.HS256).build();
        String token = codificadorJwt.encode(JwtEncoderParameters.from(cabecalho, dados)).getTokenValue();
        return new TokenGerado(token, expiraEm);
    }

    public record TokenGerado(String valor, Instant expiraEm) {
    }
}
