package br.com.planejadorviagens.seguranca;

import java.nio.charset.StandardCharsets;
import java.time.Duration;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Configuração do token de acesso (seção "seguranca.jwt" do application.yml).
 * A API não sobe se o segredo estiver ausente ou curto demais.
 */
@ConfigurationProperties("seguranca.jwt")
public record PropriedadesJwt(String segredo, Duration validade, String emissor) {

    /** HMAC-SHA256 exige chave de pelo menos 256 bits. */
    private static final int TAMANHO_MINIMO_BYTES = 32;

    public PropriedadesJwt {
        if (segredo == null || segredo.getBytes(StandardCharsets.UTF_8).length < TAMANHO_MINIMO_BYTES) {
            throw new IllegalStateException(
                    "JWT_SEGREDO ausente ou curto: defina no backend/.env uma chave aleatória com pelo menos "
                            + TAMANHO_MINIMO_BYTES + " caracteres (ver backend/.env.exemplo).");
        }
        if (validade == null || validade.isNegative() || validade.isZero()) {
            throw new IllegalStateException("seguranca.jwt.validade precisa ser positiva.");
        }
    }
}
