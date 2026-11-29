import { adapterOas } from '@kubb/adapter-oas';
import { parserTs, parserTsx } from '@kubb/parser-ts';
import { pluginTs } from '@kubb/plugin-ts';
import { pluginZod } from '@kubb/plugin-zod';

export default {
  input: '../../docs/specs/openapi.json',
  output: {
    path: './src/api/generated',
    clean: true,
  },
  adapter: adapterOas({ validate: true }),
  parsers: [parserTs(), parserTsx()],
  plugins: [
    pluginTs({
      output: {
        path: './types',
      },
      enumType: 'enum',
    }),
    pluginZod({
      output: {
        path: './zod',
      },
      typed: true,
      unknownType: 'unknown',
    }),
  ],
};
