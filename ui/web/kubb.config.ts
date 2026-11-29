import { pluginClient } from '@kubb/plugin-client';
import { pluginOas } from '@kubb/plugin-oas';
import { pluginTs } from '@kubb/plugin-ts';
import { pluginZod } from '@kubb/plugin-zod';

export default {
  input: {
    path: '../../docs/specs/openapi.json',
  },
  output: {
    path: './src/api/generated',
    clean: true,
  },
  plugins: [
    pluginOas({
      validate: true,
    }),
    pluginTs({
      output: {
        path: './types',
      },
    }),
    pluginZod({
      output: {
        path: './zod',
      },
      typed: true,
      unknownType: 'unknown',
    }),
    pluginClient({
      output: {
        path: './clients',
      },
      importPath: '../../client',
      parser: 'zod',
    }),
  ],
};
